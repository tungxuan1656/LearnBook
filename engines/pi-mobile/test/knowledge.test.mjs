import assert from "node:assert/strict";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { copySqliteSnapshot, openSqliteWithMode, providerConfig, sseText, sseToolCalls, StudyEngineRuntime } from "./helpers/runtime.mjs";

const defaults = { presetId: "qa_tutor", presetPrompt: "", reviewedDestination: "https://example.test/v1", model: { provider: "mock-local", modelId: "mock-model" } };
const call = (name, args) => ({ id: name, name, argumentsJSON: JSON.stringify(args) });
const delivery = (result) => sseToolCalls([call("practice_deliver", { result })]);
const offline = () => new Response('{"error":{"message":"provider offline"}}', { status: 400 });

async function fixture(t) {
	const directory = await mkdtemp(join(tmpdir(), "learnbook-knowledge-"));
	const db = join(directory, "sessions.sqlite");
	const requests = [];
	const events = [];
	let nextResponse;
	let requestNumber = 0;
	globalThis.window = { webkit: { messageHandlers: { pi: { postMessage: async ({ params }) => { events.push(params); } } } } };
	const open = async (path = db) => {
		const runtime = new StudyEngineRuntime({
			generation: 1,
			openDatabase: async (_, mode) => openSqliteWithMode(path, mode),
			providers: providerConfig,
			customFetch: async (_, init) => {
				requests.push(JSON.parse(init.body));
				return nextResponse();
			},
		});
		await runtime.openReadOnly();
		return runtime;
	};
	let runtime = await open();
	t.after(async () => {
		await runtime.closeHarness();
		delete globalThis.window;
		await rm(directory, { recursive: true, force: true });
	});
	const send = (session, input, response = () => { throw new Error("Unexpected provider call"); }) => {
		nextResponse = response;
		const id = String(++requestNumber);
		return runtime.sendTurn({ ...defaults, sessionId: session.id, kind: session.kind, turnId: id, requestId: id,
			capabilityToken: id, ...input });
	};
	const create = (kind, fields) => runtime.createSession({ ...defaults, kind, title: kind, ...fields });
	const transcript = (session) => runtime.getTranscript(session.id);
	const lesson = async (book, fields, knowledgeIds) => {
		const session = await create("learn", fields);
		if (book) await runtime.updateAttachments({ sessionId: session.id, expectedAliases: [], expectedNextAliasIndex: 1,
			action: { type: "attach", ...book } });
		const teach = (input, response) => send(session, { books: book ? [book] : [], ...input }, response);
		await teach({ text: "Learn cubes", knowledgeIds, ...(book ? { userSources: [{ bookKey: book.bookKey, importId: book.importId,
			unitIndex: 1, format: book.format }] } : {}) }, () => sseToolCalls([call("learn_ask_question", {
			prompt: "Which is a cube?", options: ["A", "B"], correctOption: 0, explanation: "A is a cube.",
		})], "Not a teaching step"));
		const { id: questionId } = (await transcript(session)).session.learning.questions[0];
		await teach({ learnAnswer: { questionId, option: 0, confidence: 80, reasoning: "" } }, () => sseToolCalls([
			call("learn_assess", { demonstratedKnowledge: ["Recognizes a cube"], gaps: [], uncertainty: [] }),
			call("learn_propose_plan", { topics: [{ id: "edges", title: "Edges", objective: "Group parallel edges", prerequisiteIds: [] }] }),
		]));
		const { revision } = (await transcript(session)).session.learning.teaching.pendingPlan;
		await teach({ learnPlanDecision: { type: "approve", revision } }, () => sseText("A cube has three families of parallel edges."));
		const { items } = await transcript(session);
		return { session, entryId: items.find(({ kind }) => kind === "assistant").entryId,
			userEntryId: items.find(({ kind }) => kind === "user").entryId };
	};
	const snapshot = async () => {
		const path = join(directory, "snapshot.sqlite");
		copySqliteSnapshot(db, path);
		const fork = await open(path);
		t.after(() => fork.closeHarness());
		return fork;
	};
	return { db, requests, events, create, send, transcript, lesson, snapshot, get rt() { return runtime; }, reopen: async () => {
		await runtime.closeHarness();
		runtime = await open();
	} };
}

test("knowledge stores verified origins and removes cross-origin links without a provider", async (t) => {
	const f = await fixture(t);
	const { session, entryId, userEntryId } = await f.lesson();
	const practice = await f.create("practice");
	await f.send(practice, { practiceAction: { type: "start", revision: 0, topic: "cube" } },
		() => delivery({ type: "problem", problem: "Count parallel edge families." }));
	const open = (await f.transcript(practice)).session.practice;
	await f.send(practice, { practiceAction: { type: "conclude", revision: open.revision, exerciseId: open.exercises[0].id } },
		() => delivery({ type: "skipped", feedback: "Group parallel edges.", solution: "There are three families." }));
	const { conclusion } = (await f.transcript(practice)).session.practice.exercises[0];
	assert.ok(Number.isSafeInteger(conclusion.entryId));
	const before = f.requests.length;
	const draft = { origin: { sessionId: session.id, entryId }, label: "  Cube edges  ", summary: "Use three parallel families." };
	await assert.rejects(f.rt.saveKnowledge({ ...draft, origin: { sessionId: session.id, entryId: userEntryId } }), /not a verified/);
	await assert.rejects(f.rt.saveKnowledge({ ...draft, origin: { sessionId: practice.id, entryId: Number(open.exercises[0].id) } }), /not a verified/);
	await assert.rejects(f.rt.saveKnowledge({ ...draft, summary: "x".repeat(1001) }), /Invalid knowledge text/);
	const first = await f.rt.saveKnowledge(draft);
	const second = await f.rt.saveKnowledge({ origin: { sessionId: practice.id, entryId: conclusion.entryId }, label: "Parallel grouping",
		summary: "Count each direction separately.", link: { type: "prerequisite", targetId: first.id } });
	assert.equal(first.label, "Cube edges");
	assert.deepEqual(first.requiredPins, []);
	assert.doesNotMatch(JSON.stringify(await f.rt.listSessions()), /knowledgeCount|knowledgeSelection|Use three parallel families/);
	await f.reopen();
	const listed = [{ ...first, sourceTitle: session.title, sourceCreatedAt: session.createdAt },
		{ ...second, sourceTitle: practice.title, sourceCreatedAt: practice.createdAt }];
	assert.deepEqual(await f.rt.listKnowledge(), listed);
	assert.deepEqual(await f.rt.suggestKnowledge({ goal: "cUBE!" }), listed);
	await f.rt.updateAttachments({ sessionId: session.id, expectedAliases: [], expectedNextAliasIndex: 1,
		action: { type: "attach", bookKey: "epub:cube", importId: "old", title: "Cube" } });
	await f.rt.updateAttachments({ sessionId: session.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
		action: { type: "detach", alias: "b1" } });
	assert.deepEqual(await f.rt.suggestKnowledge({ goal: "cube" }), []);
	assert.equal((await f.rt.listKnowledge()).find(({ id }) => id === first.id).unavailable, true);
	await assert.rejects(f.rt.saveKnowledge(draft), /not a verified/);
	await f.rt.deleteSession(session.id);
	const { link: _link, ...unlinked } = second;
	assert.deepEqual(await f.rt.listKnowledge(), [{ ...unlinked, sourceTitle: practice.title, sourceCreatedAt: practice.createdAt }]);
	const storage = await openSqliteWithMode(f.db, "readOnly");
	try {
		assert.equal(await storage.get("SELECT id FROM documents WHERE owner_id = ?", session.id), undefined);
	} finally {
		await storage.close();
	}
	assert.equal(await f.rt.removeKnowledge(second.id), null);
	assert.deepEqual(await f.rt.listKnowledge(), []);
	const current = await openSqliteWithMode(f.db, "readOnly");
	try {
		const revisions = await current.all(`SELECT r.content FROM document_revisions r JOIN documents d ON d.id = r.document_id
			WHERE d.owner_id = ? AND d.kind LIKE '%learnbook.knowledge%'`, practice.id);
		assert.ok(revisions.length > 0);
		assert.doesNotMatch(JSON.stringify(revisions), /Count each direction separately/);
	} finally {
		await current.close();
	}
	assert.equal(f.requests.length, before);
});

test("knowledge requires explicit first-turn selection and revalidates before later sends and Retry", async (t) => {
	const f = await fixture(t);
	const { session: origin, entryId } = await f.lesson(undefined, { title: "LOCAL SOURCE TITLE" });
	assert.equal(origin.followUpUnavailable, undefined);
	const draft = { origin: { sessionId: origin.id, entryId }, label: "Cube", summary: "REVIEWED PARALLEL FAMILIES" };
	const record = await f.rt.saveKnowledge(draft);
	const linked = await f.rt.saveKnowledge({ ...draft, label: "Edges", summary: "UNSELECTED NEIGHBOR", link: { type: "related", targetId: record.id } });
	const chat = await f.create("chat");
	await assert.rejects(f.send(chat, { text: "Cube", knowledgeIds: [record.id] }), /Only a new Learn or Practice/);
	const empty = await f.create("learn");
	await f.send(empty, { text: "Cube", knowledgeIds: [] }, offline);
	assert.doesNotMatch(JSON.stringify(f.requests.at(-1)), /learnbook_reviewed_knowledge|REVIEWED PARALLEL FAMILIES/);
	await assert.rejects(f.send(empty, { text: "New goal", knowledgeIds: [record.id] }), /Only the first Learn goal/);

	const practice = await f.create("practice");
	const start = { type: "start", revision: 0, topic: "cube" };
	await assert.rejects(f.send(practice, { practiceAction: start, knowledgeIds: [record.id, record.id] }), /Invalid knowledge selection/);
	await f.send(practice, { practiceAction: start, knowledgeIds: [record.id] }, offline);
	const admitted = JSON.stringify(f.requests.at(-1));
	assert.match(admitted, /REVIEWED PARALLEL FAMILIES/);
	assert.doesNotMatch(admitted, /UNSELECTED NEIGHBOR|LOCAL SOURCE TITLE|sourceTitle|sourceCreatedAt/);
	await f.reopen();
	const retry = async (response) => f.send(practice, { practiceAction: { type: "retry",
		revision: (await f.transcript(practice)).session.practice.revision } }, response);
	await retry(offline);
	assert.match(JSON.stringify(f.requests.at(-1)), /REVIEWED PARALLEL FAMILIES/);
	await f.rt.removeKnowledge(record.id);
	assert.equal((await f.rt.listKnowledge())[0].link, undefined);
	const replacement = await f.rt.saveKnowledge(draft);
	assert.notEqual(replacement.id, record.id);
	const before = f.requests.length;
	await assert.rejects(retry(), /start a new Learn or Practice session/);
	assert.equal(f.requests.length, before);

	const learn = await f.create("learn", { bookKey: "epub:geometry", importId: "rev-1", spoilerGuardEnabled: false });
	const book = { alias: "b1", bookKey: "epub:geometry", importId: "rev-1", format: "epub", title: "Geometry",
		committedUnitIndex: 1, maxAllowedUnit: 1, spoilerGuardEnabled: false };
	await f.send(learn, { text: "Geometry", books: [book], knowledgeIds: [linked.id] }, offline);
	assert.match(JSON.stringify(f.requests.at(-1)), /UNSELECTED NEIGHBOR/);
	await f.send(learn, { continueInterrupted: true, books: [book] }, offline);
	const scoped = f.requests.length;
	await assert.rejects(f.send(learn, { continueInterrupted: true, books: [{ ...book, maxAllowedUnit: 2 }] }), /no longer available/);
	await f.rt.updateAttachments({ sessionId: learn.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
		action: { type: "setSpoilerGuard", alias: "b1", spoilerGuardEnabled: true } });
	await assert.rejects(f.send(learn, { continueInterrupted: true, books: [{ ...book, spoilerGuardEnabled: true }] }), /no longer available/);
	await f.rt.updateAttachments({ sessionId: learn.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
		action: { type: "upgradeRevision", alias: "b1", importId: "rev-2", title: "Geometry" } });
	await assert.rejects(f.send(learn, { continueInterrupted: true, books: [{ ...book, alias: "b2", importId: "rev-2", spoilerGuardEnabled: true }] }), /no longer available/);
	await f.rt.updateAttachments({ sessionId: learn.id, expectedAliases: ["b2"], expectedNextAliasIndex: 3,
		action: { type: "detach", alias: "b2" } });
	await assert.rejects(f.send(learn, { continueInterrupted: true }), /no longer available/);

	const inherited = await f.lesson(undefined, undefined, [linked.id]);
	await f.reopen();
	assert.equal((await f.transcript(inherited.session)).session.followUpUnavailable, true);
	assert.equal((await f.rt.listSessions()).find(({ id }) => id === inherited.session.id).followUpUnavailable, true);
	await assert.rejects(f.create("followUp", { followUp: { sessionId: inherited.session.id, entryId: inherited.entryId } }), /unavailable for follow-up/);
	await f.rt.deleteSession(origin.id);
	await assert.rejects(f.send(inherited.session, { text: "Continue" }), /no longer available/);
	assert.equal(f.requests.length, scoped + 3);
});


test("exact book scope gates knowledge and linked Practice before provider admission", async (t) => {
	const f = await fixture(t);
	const book = { alias: "b1", bookKey: "epub:cube", importId: "rev-1", format: "epub", title: "Cube",
		committedUnitIndex: 1, maxAllowedUnit: 1, spoilerGuardEnabled: true };
	const { session, entryId } = await f.lesson(book);
	const origin = { sessionId: session.id, entryId };
	const draft = { origin, label: "Cube", summary: "BOOK-SCOPED CUBES", books: [book] };
	const changed = { ...book, committedUnitIndex: 2, maxAllowedUnit: 2 };
	await assert.rejects(f.rt.saveKnowledge({ ...draft, books: [changed] }), /not a verified/);
	const memory = await f.rt.saveKnowledge(draft);
	assert.deepEqual(memory.sources.map(({ unitIndex }) => unitIndex), [1]);
	assert.deepEqual((await f.rt.suggestKnowledge({ goal: "cube", books: [book] })).map(({ id }) => id), [memory.id]);
	assert.deepEqual(await f.rt.suggestKnowledge({ goal: "cube", books: [changed] }), []);
	const otherBook = { ...book, alias: "b2", bookKey: "epub:shapes", title: "Shapes" };
	assert.deepEqual(await f.rt.suggestKnowledge({ goal: "cube", books: [book, otherBook] }), []);
	assert.equal((await f.rt.listKnowledge([book, otherBook]))[0].unavailable, true);
	const multiBook = await f.create("learn", book);
	await f.rt.updateAttachments({ sessionId: multiBook.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
		action: { type: "attach", ...otherBook } });
	const beforeAdmission = f.requests.length;
	await assert.rejects(f.send(multiBook, { text: "Cube", books: [book, otherBook], knowledgeIds: [memory.id] }), /no longer available/);
	assert.equal(f.requests.length, beforeAdmission);
	const practice = await f.create("practice", { ...book, bookTitle: book.title, practiceOrigin: origin, practiceBooks: [book] });
	assert.equal(practice.practice.seed.entryId, entryId);
	await f.send(practice, { books: [book], practiceAction: { type: "startLesson", revision: 0 }, knowledgeIds: [memory.id] }, offline);
	assert.match(JSON.stringify(f.requests.at(-1)), /BOOK-SCOPED CUBES/);
	await f.reopen();
	const revision = (await f.transcript(practice)).session.practice.revision;
	const retry = { books: [book], practiceAction: { type: "retry", revision } };
	const count = f.requests.length;
	await assert.rejects(f.send(practice, { ...retry, reviewedDestination: "https://other.test/v1" }), /destination changed/);
	await assert.rejects(f.send(practice, { ...retry, books: [changed] }), /source or destination changed/);
	await f.rt.updateAttachments({ sessionId: session.id, expectedAliases: ["b1"], expectedNextAliasIndex: 2,
		action: { type: "detach", alias: "b1" } });
	await assert.rejects(f.send(practice, retry), /source or destination changed/);
	assert.equal((await f.rt.listKnowledge([book]))[0].unavailable, true);
	assert.equal(f.requests.length, count);
	const fresh = await f.create("practice", { ...book, practiceOrigin: origin, practiceBooks: [book] });
	assert.equal(fresh.practice.seed, undefined);
	assert.deepEqual(fresh.attachments, []);
});


test("Teach persists approved revisions and repairs an incorrect free recall on the same topic", async (t) => {
	const f = await fixture(t);
	const session = await f.create("learn");
	const topics = [{ id: "edges", title: "Edges", objective: "Group parallel edges", prerequisiteIds: [] }];
	const respond = (...responses) => () => responses.shift() ?? sseText("Waiting for the learner.");
	const recall = (prompt) => call("learn_ask_question", { stage: "check", recall: true, topicId: "edges", prompt,
		options: [], correctOption: -1, explanation: "SECRET RECALL RUBRIC" });
	const progress = () => f.transcript(session).then(({ session }) => session.learning);
	await f.send(session, { text: "Learn cubes" }, respond(sseToolCalls([call("learn_propose_plan", { topics })], "PREMATURE LESSON")));
	assert.equal((await progress()).teaching.pendingPlan, undefined);
	assert.doesNotMatch(JSON.stringify((await f.transcript(session)).items), /PREMATURE LESSON/);
	await f.send(session, { text: "Start the diagnostic" }, respond(sseToolCalls([call("learn_ask_question", {
		prompt: "Which is a cube?", options: ["A", "B"], correctOption: 0, explanation: "A is a cube.",
	})])));
	const probe = (await progress()).questions.at(-1);
	await f.send(session, { learnAnswer: { questionId: probe.id, option: 0, confidence: 80, reasoning: "" } }, respond(sseToolCalls([
		call("learn_assess", { demonstratedKnowledge: ["Recognizes a cube"], gaps: [], uncertainty: [] }),
		call("learn_propose_plan", { topics: [{ ...topics[0], prerequisiteIds: ["edges"] }] }),
	])));
	assert.equal((await progress()).teaching.pendingPlan, undefined);
	await f.send(session, { text: "Propose the plan" }, respond(sseToolCalls([call("learn_propose_plan", { topics })])));
	const original = (await progress()).teaching.pendingPlan.revision;
	await f.reopen();
	const revise = { learnPlanDecision: { type: "revise", revision: original, instruction: "Use a box" } };
	await f.send(session, revise, offline);
	await f.reopen();
	assert.equal((await progress()).teaching.revisionRequested, true);
	await assert.rejects(f.send(session, revise), /already has a request/);
	await f.send(session, { continueInterrupted: true }, respond(sseToolCalls([call("learn_propose_plan", { topics })])));
	const revision = (await progress()).teaching.pendingPlan.revision;
	assert.notEqual(original, revision);
	await assert.rejects(f.send(session, { learnPlanDecision: { type: "approve", revision: original } }), /revision/i);
	await f.send(session, { learnPlanDecision: { type: "approve", revision } }, respond(sseToolCalls([
		call("learn_select_topic", { topicId: "edges" }), recall("How many edge families does a cube have?"),
	], "Look at a box.")));
	await f.reopen();
	const first = (await progress()).questions.at(-1);
	assert.equal(first.recall, true);
	assert.equal(first.topicId, "edges");
	assert.doesNotMatch(JSON.stringify(await f.transcript(session)), /SECRET RECALL RUBRIC/);
	await assert.rejects(f.send(session, { learnAnswer: { questionId: first.id, option: null, confidence: 80, reasoning: "", recallText: " " } }), /Invalid free recall/);
	await f.send(session, { learnAnswer: { questionId: first.id, option: null, confidence: 80, reasoning: "", recallText: "One" } }, respond(sseToolCalls([
		call("learn_grade_recall", { questionId: first.id, outcome: "incorrect", feedback: "Group edges by direction." }),
		call("learn_complete_topic", { topicId: "edges" }), recall("How would you group the edges of a rectangular box?"),
	])));
	const learned = await progress();
	assert.equal(learned.questions.at(-2).outcome, "incorrect");
	assert.equal(learned.questions.at(-2).feedback, "Group edges by direction.");
	assert.equal(learned.questions.at(-1).topicId, "edges");
	assert.notEqual(learned.questions.at(-1).prompt, first.prompt);
	assert.equal(learned.teaching.approvedPlan.topics[0].status, "pending");
	const teaching = (await f.transcript(session)).items.find(({ text }) => text === "Look at a box.");
	const linked = await f.create("practice", { practiceOrigin: { sessionId: session.id, entryId: teaching.entryId } });
	assert.equal(linked.practice.seed.topicId, "edges");
	assert.match(linked.practice.seed.excerpt, /struggled/);
	const check = learned.questions.at(-1);
	const rewritten = { ...topics[0], objective: "Explain why a diagonal is not an edge" };
	const earlierProse = "Prose before an ordinary proposal";
	const ordinaryProse = "Prose beside an ordinary proposal";
	const providerWaiting = Promise.withResolvers();
	const finishProposal = Promise.withResolvers();
	const fromEvent = f.events.length;
	let proposalRound = false;
	const ordinary = f.send(session, { learnAnswer: { questionId: check.id, option: null, confidence: 80, reasoning: "", recallText: "By direction" } }, () => {
		if (!proposalRound) {
			proposalRound = true;
			return sseToolCalls([call("learn_grade_recall", { questionId: check.id, outcome: "correct", feedback: "Correct." })], earlierProse);
		}
		providerWaiting.resolve();
		return sseToolCalls([call("learn_propose_plan", { topics: [rewritten] })], ordinaryProse, undefined, finishProposal.promise);
	});
	try {
		// In the second provider round, the first round's assistant entry is already durable.
		await Promise.race([providerWaiting.promise, ordinary.then(() => assert.fail("Expected a second provider round"))]);
		assert.doesNotMatch(JSON.stringify((await f.transcript(session)).items), /Prose before an ordinary proposal/);
		const crashed = await f.snapshot();
		const reopened = await crashed.getTranscript(session.id);
		assert.equal(reopened.interrupted, true);
		assert.doesNotMatch(JSON.stringify(reopened.items), /Prose before an ordinary proposal/);
		await crashed.ensureWritableAndRecovered();
		assert.doesNotMatch(JSON.stringify((await crashed.getTranscript(session.id)).items), /Prose before an ordinary proposal/);
	} finally {
		finishProposal.resolve();
		await ordinary;
	}
	const ordinaryResult = await ordinary;
	assert.equal(ordinaryResult.status, "done");
	assert.equal(ordinaryResult.text, "");
	assert.ok(!f.events.slice(fromEvent).some(({ type }) => type === "text_delta"));
	const proposed = (await progress()).teaching.pendingPlan.revision;
	const failedProse = "Revision prose without a proposal";
	const proposedProse = "Revision prose beside a proposal";
	const revisionRequest = { learnPlanDecision: { type: "revise", revision: proposed, instruction: "Keep the diagonal example short" } };
	const noProposal = await f.send(session, revisionRequest, () => sseText(failedProse));
	assert.equal(noProposal.status, "unanswered");
	assert.match(noProposal.error, /did not deliver a valid proposal/);
	assert.equal(noProposal.text, "");
	assert.equal((await f.transcript(session)).interrupted, true);
	const originalInput = f.requests.at(-1).messages.findLast(({ role }) => role === "user");
	assert.match(JSON.stringify(originalInput), /Keep the diagonal example short/);
	const beforeRetry = f.requests.length;
	await f.reopen();
	const interrupted = await f.transcript(session);
	assert.equal(interrupted.interrupted, true);
	assert.equal(interrupted.session.learning.teaching.pendingPlan.revision, proposed);
	assert.equal(interrupted.session.learning.teaching.revisionRequested, true);
	assert.ok(interrupted.items.some(({ text }) => text === "Look at a box."));
	assert.ok(!interrupted.items.some(({ text }) => text === failedProse));
	assert.equal(f.requests.length, beforeRetry);
	await assert.rejects(f.send(session, revisionRequest), /already has a request/);
	const retried = await f.send(session, { continueInterrupted: true }, () => sseToolCalls([
		call("learn_propose_plan", { topics: [rewritten] }),
	], proposedProse));
	assert.equal(retried.status, "done");
	assert.equal(retried.text, "");
	assert.deepEqual(f.requests.at(-1).messages.findLast(({ role }) => role === "user"), originalInput);
	const proposedSnapshot = await f.transcript(session);
	assert.equal(proposedSnapshot.interrupted, false);
	assert.equal(proposedSnapshot.session.learning.teaching.pendingPlan.revision, proposed + 1);
	assert.ok(!proposedSnapshot.items.some(({ text }) => text === failedProse || text === proposedProse));
	await assert.rejects(f.send(session, { continueInterrupted: true }), /cannot be continued/);
	await f.send(session, { learnPlanDecision: { type: "approve", revision: proposed + 1 } }, respond(sseToolCalls([
		call("learn_select_topic", { topicId: "edges" }), call("learn_complete_topic", { topicId: "edges" }),
	]), sseText("A diagonal crosses a face.")));
	await f.reopen();
	const final = await f.transcript(session);
	assert.equal(final.session.learning.teaching.approvedPlan.topics[0].status, "pending");
	assert.ok(final.items.some(({ text }) => text === "A diagonal crosses a face."));
	const hiddenProse = [failedProse, proposedProse, earlierProse, ordinaryProse];
	assert.ok(!final.items.some(({ text }) => hiddenProse.includes(text)));
	const db = await openSqliteWithMode(f.db, "readOnly");
	const hidden = await db.all(`SELECT id FROM entries WHERE conversation_id = ? AND (${hiddenProse.map(() => "record LIKE ?").join(" OR ")})`,
		session.id, ...hiddenProse.map((text) => `%${text}%`));
	await db.close();
	assert.equal(hidden.length, hiddenProse.length);
	for (const { id: entryId } of hidden) {
		const origin = { sessionId: session.id, entryId };
		await assert.rejects(f.create("followUp", { followUp: origin }), /unavailable for follow-up/);
		assert.equal((await f.create("practice", { practiceOrigin: origin })).practice.seed, undefined);
		await assert.rejects(f.rt.saveKnowledge({ origin, label: "Edges", summary: "Only use verified teaching steps" }), /not a verified/);
	}
	const historical = await f.create("practice", { practiceOrigin: { sessionId: session.id, entryId: teaching.entryId } });
	assert.equal(historical.practice.seed.topicId, undefined);
	assert.equal(historical.practice.seed.excerpt, "Look at a box.");
});

test("Canceling a Teach proposal resumes only an already approved lesson", async (t) => {
	const f = await fixture(t);
	const session = await f.create("learn");
	const topics = [{ id: "edges", title: "Edges", objective: "Group parallel edges", prerequisiteIds: [] }];
	const propose = call("learn_propose_plan", { topics });
	const pending = async () => (await f.transcript(session)).session.learning.teaching.pendingPlan.revision;
	const decide = (type, revision, response) => f.send(session, { learnPlanDecision: { type, revision } }, response);
	await f.send(session, { text: "Learn cubes" }, () => sseToolCalls([call("learn_ask_question", {
		prompt: "Which is a cube?", options: ["A", "B"], correctOption: 0, explanation: "A is a cube.",
	})]));
	const { id: questionId } = (await f.transcript(session)).session.learning.questions[0];
	await f.send(session, { learnAnswer: { questionId, option: 0, confidence: 80, reasoning: "" } }, () => sseToolCalls([
		call("learn_assess", { demonstratedKnowledge: ["Recognizes a cube"], gaps: [], uncertainty: [] }), propose,
	]));
	const initialCancel = "Do not teach after canceling the first plan.";
	assert.equal((await decide("cancel", await pending(), () => sseText(initialCancel))).text, "");
	await f.reopen();
	assert.doesNotMatch(JSON.stringify(await f.transcript(session)), /Do not teach after canceling/);

	await f.send(session, { text: "Propose a plan again" }, () => sseToolCalls([propose]));
	const approved = await pending();
	await decide("approve", approved, () => sseText("Three directions form three families."));
	await f.send(session, { text: "Review a revision" }, () => sseToolCalls([propose]));
	const revision = await pending();
	await f.reopen();
	const resumedProse = "Start by grouping each direction.";
	const resumed = await decide("cancel", revision, () => sseToolCalls([
		call("learn_select_topic", { topicId: "edges" }),
		call("learn_ask_question", { stage: "check", topicId: "edges", prompt: "How many families?",
			options: ["Two", "Three"], correctOption: 1, explanation: "One per direction." }),
	], resumedProse));
	assert.equal(resumed.status, "done");
	assert.ok(!f.events.some(({ type }) => type === "text_delta"));
	await f.reopen();
	const { session: snapshot, items } = await f.transcript(session);
	assert.equal(snapshot.learning.teaching.approvedPlan.revision, approved);
	assert.equal(snapshot.learning.teaching.pendingPlan, undefined);
	assert.equal(snapshot.learning.questions.at(-1).prompt, "How many families?");
	assert.ok(!items.some(({ text }) => text === initialCancel));
	const entryId = items.find(({ text }) => text === resumedProse).entryId;
	const origin = { sessionId: session.id, entryId };
	assert.equal((await f.create("followUp", { followUp: origin })).followUp.excerpt, resumedProse);
	assert.equal((await f.create("practice", { practiceOrigin: origin })).practice.seed.entryId, entryId);
	assert.equal((await f.rt.saveKnowledge({ origin, label: "Edges", summary: "One family per direction" })).label, "Edges");
});

test("Reopen recovers a Teach lesson settled before its visibility was saved", async (t) => {
	const f = await fixture(t);
	const { session } = await f.lesson();
	const harness = f.rt.requireHarness();
	const submission = harness.submission.bind(harness);
	let crashed;
	harness.submission = async (...args) => {
		const handle = await submission(...args);
		return { id: handle.id, wait: async (context) => {
			const settled = await handle.wait(context);
			crashed = await f.snapshot();
			return settled;
		} };
	};
	const prose = "A settled explanation survives restart.";
	const result = await f.send(session, { text: "Explain again" }, () => sseText(prose));
	assert.equal(result.text, prose);
	const reopened = await crashed.getTranscript(session.id);
	assert.equal(reopened.interrupted, false);
	const entryId = reopened.items.find(({ text }) => text === prose).entryId;
	const origin = { sessionId: session.id, entryId };
	const saved = await crashed.saveKnowledge({ origin, label: "Edges", summary: "Group by direction" });
	assert.equal(saved.origin.entryId, entryId);
});
