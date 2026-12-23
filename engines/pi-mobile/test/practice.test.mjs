import assert from "node:assert/strict";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { openSqliteWithMode, providerConfig, sseText, sseToolCalls, StudyEngineRuntime } from "./helpers/runtime.mjs";

const defaults = { presetId: "qa_tutor", presetPrompt: "", reviewedDestination: "https://example.test/v1", model: { provider: "mock-local", modelId: "mock-model" } };
const delivery = (id, result) => ({ id, name: "practice_deliver", argumentsJSON: JSON.stringify({ result }) });

test("practice fences actions and restores attempts, hints and drafts without replay", async () => {
	const directory = await mkdtemp(join(tmpdir(), "learnbook-practice-"));
	const db = join(directory, "sessions.sqlite");
	const requests = [];
	const events = [];
	globalThis.window = { webkit: { messageHandlers: { pi: { postMessage: async ({ params }) => events.push(params) } } } };
	const responses = [
		() => sseToolCalls([
			delivery("problem", { type: "problem", problem: "How many edges does a cube have? Explain." }),
			delivery("extra", { type: "skipped", feedback: "Skipped", solution: "PRIVATE SOLUTION" }),
		], "RAW MODEL TEXT", "RAW REASONING"),
		() => sseToolCalls([delivery("hint", { type: "hint", hint: "Count the top face first." })]),
		() => new Response('{"error":{"message":"provider offline"}}', { status: 400 }),
		() => sseToolCalls([delivery("feedback", { type: "retry", feedback: "You counted only the vertical edges." })]),
		() => sseText("UNSTRUCTURED SOLUTION"),
		() => sseToolCalls([delivery("finish", { type: "skipped", feedback: "Review each group.", solution: "Four top, four bottom, four vertical." })]),
		() => sseToolCalls([delivery("next", { type: "problem", problem: "Count the edges of a triangular prism." })]),
	];
	const open = async () => {
		const runtime = new StudyEngineRuntime({
			generation: 1,
			openDatabase: async (_, mode) => openSqliteWithMode(db, mode),
			providers: providerConfig,
			customFetch: async (_, init) => {
				requests.push(JSON.parse(init.body));
				return responses.shift()();
			},
		});
		await runtime.openReadOnly();
		return runtime;
	};
	let rt = await open();
	let counter = 0;
	try {
		const session = await rt.createSession({ ...defaults, title: "Geometry practice", kind: "practice" });
		const snapshot = () => rt.getTranscript(session.id);
		const state = async () => (await snapshot()).session.practice;
		const fence = async () => {
			const { revision, exercises } = await state();
			return { revision, exerciseId: exercises.at(-1)?.id };
		};
		const turn = async (action, overrides = {}) => {
			const id = String(++counter);
			return rt.sendTurn({ ...defaults, sessionId: session.id, kind: "practice", turnId: id, requestId: id,
				capabilityToken: id, practiceAction: { ...await fence(), ...action }, ...overrides });
		};
		assert.deepEqual(await rt.listSessions(undefined, "learn"), []);
		assert.equal(requests.length, 0);
		await assert.rejects(turn({ type: "start", topic: "geometry" }, { text: "bypass" }), /kind does not match/);
		assert.equal((await turn({ type: "start", topic: "geometry" }, { requestId: "start" })).status, "done");
		assert.deepEqual(requests[0].tools.map(tool => tool.function.name), ["practice_deliver"]);
		const started = await state();
		const first = started.exercises[0];
		assert.ok(first, JSON.stringify(started));
		assert.equal(first.problem, "How many edges does a cube have? Explain.");
		assert.doesNotMatch(JSON.stringify([await snapshot(), events]), /RAW MODEL TEXT|RAW REASONING|PRIVATE SOLUTION/);
		await assert.rejects(turn({ type: "hint" }, { requestId: "start" }), /already used/);
		await assert.rejects(turn({ type: "next" }), /Conclude/);
		assert.equal(requests.length, 1);
		const stale = await fence();
		await rt.savePracticeDraft({ sessionId: session.id, ...stale, draft: "My first draft" });
		await assert.rejects(turn({ type: "hint", ...stale }), /no longer matches/);
		assert.equal(requests.length, 1);
		await rt.closeHarness();
		rt = await open();
		assert.equal((await state()).exercises[0].draft, "My first draft");
		assert.equal((await turn({ type: "hint" })).status, "done");
		assert.equal((await turn({ type: "submit", answer: "Four vertical edges" })).status, "unanswered");
		await rt.closeHarness();
		rt = await open();
		assert.equal(requests.length, 3);
		assert.equal((await snapshot()).interrupted, true);
		assert.deepEqual((await state()).exercises[0].attempts, [{ answer: "Four vertical edges" }]);
		await assert.rejects(turn({ type: "submit", answer: "Retry by duplicating" }), /no longer matches/);
		assert.equal((await turn({ type: "retry" })).status, "done");
		const openExercise = (await state()).exercises[0];
		assert.equal(openExercise.id, first.id);
		assert.deepEqual(openExercise.hints, ["Count the top face first."]);
		assert.deepEqual(openExercise.attempts, [{ answer: "Four vertical edges", feedback: "You counted only the vertical edges." }]);
		assert.equal(openExercise.conclusion, undefined);
		assert.equal((await turn({ type: "conclude" })).status, "unanswered");
		assert.doesNotMatch(JSON.stringify([await snapshot(), events]), /UNSTRUCTURED SOLUTION/);
		const retryConclusion = await turn({ type: "retry" });
		assert.equal(retryConclusion.status, "done", JSON.stringify({ retryConclusion, requests: requests.length }));
		assert.equal((await state()).exercises[0].conclusion.solution, "Four top, four bottom, four vertical.");
		assert.equal(requests.length, 6);
		assert.equal((await state()).exercises.length, 1);
		await turn({ type: "next" });
		assert.equal((await state()).exercises.length, 2);

		const lesson = await rt.createSession({ ...defaults, title: "Geometry", kind: "learn" });
		const teach = (requestId, input) => rt.sendTurn({ ...defaults, sessionId: lesson.id, kind: "learn",
			turnId: requestId, requestId, capabilityToken: requestId, ...input });
		const call = (name, args) => ({ id: name, name, argumentsJSON: JSON.stringify(args) });
		const teaching = async () => (await rt.getTranscript(lesson.id)).session.learning;
		responses.push(() => sseToolCalls([call("learn_ask_question", { prompt: "Which is a cube?", options: ["A", "B"],
			correctOption: 0, explanation: "A is a cube." })], "Unapproved teaching"));
		await teach("goal", { text: "Learn about cube edges" });
		assert.doesNotMatch(JSON.stringify([await rt.getTranscript(lesson.id), events]), /Unapproved teaching/);
		responses.push(() => sseToolCalls([
			call("learn_assess", { demonstratedKnowledge: ["Recognizes a cube"], gaps: [], uncertainty: [] }),
			call("learn_propose_plan", { topics: [{ id: "edges", title: "Edges", objective: "Group parallel edges", prerequisiteIds: [] }] }),
		]));
		const { id: questionId } = (await teaching()).questions[0];
		await teach("probe", { learnAnswer: { questionId, option: 0, confidence: 80, reasoning: "" } });
		await rt.closeHarness();
		rt = await open();
		const { revision } = (await teaching()).teaching.pendingPlan;
		await assert.rejects(teach("stale", { learnPlanDecision: { type: "approve", revision: revision + 1 } }), /revision/i);
		responses.push(() => sseText("A cube has mutually perpendicular families of edges."));
		await teach("approve", { learnPlanDecision: { type: "approve", revision } });
		const { entryId } = (await rt.getTranscript(lesson.id)).items.find(item => item.kind === "assistant");
		const practiceOrigin = { sessionId: lesson.id, entryId };
		const prior = requests.length;
		const linked = await rt.createSession({ ...defaults, title: "Review lesson", kind: "practice", practiceOrigin });
		assert.match(linked.practice.seed.excerpt, /perpendicular families/);
		assert.equal(requests.length, prior);
		const linkedTurn = (id, action) => rt.sendTurn({ ...defaults, sessionId: linked.id, kind: "practice", turnId: id,
			requestId: id, capabilityToken: id, practiceAction: action });
		responses.push(() => sseToolCalls([delivery("linked", { type: "problem", problem: "Describe an edge family." })]));
		await linkedTurn("linked", { type: "startLesson", revision: 0 });
		assert.match(JSON.stringify(requests[prior].messages), /perpendicular families/);
		const exercise = (await rt.getTranscript(linked.id)).session.practice.exercises[0];
		await rt.updateAttachments({ sessionId: lesson.id, expectedAliases: [], expectedNextAliasIndex: 1,
			action: { type: "attach", bookKey: "epub:geometry", importId: "rev-1", title: "Geometry" } });
		await rt.updateAttachments({ sessionId: lesson.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
			action: { type: "detach", alias: "b1" } });
		assert.equal((await rt.createSession({ ...defaults, title: "No reuse", kind: "practice", practiceOrigin })).practice.seed, undefined);
		await assert.rejects(linkedTurn("detached", { type: "hint", revision: 2, exerciseId: exercise.id }), /fresh practice topic/);
		await rt.deleteSession(lesson.id);
		assert.equal((await rt.getTranscript(linked.id)).session.practice.exercises[0].id, exercise.id);
		await assert.rejects(linkedTurn("deleted", { type: "hint", revision: 2, exerciseId: exercise.id }), /fresh practice topic/);
		assert.equal(requests.length, prior + 1);
	} finally {
		await rt.closeHarness();
		delete globalThis.window;
		await rm(directory, { recursive: true, force: true });
	}
});
