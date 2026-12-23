import { type Static, Type } from "typebox";
import { Value } from "typebox/value";

const maxTopics = 10;
const text = (maxLength: number) => Type.String({ minLength: 1, maxLength, pattern: "\\S" });
const observations = Type.Array(text(500), { maxItems: 10 });
const topicId = Type.String({ minLength: 1, maxLength: 64, pattern: "^[A-Za-z0-9_-]+$" });

export const diagnosticAssessmentSchema = Type.Object({
	demonstratedKnowledge: observations,
	gaps: observations,
	uncertainty: observations,
}, { additionalProperties: false });

export const teachingPlanProposalSchema = Type.Object({
	topics: Type.Array(Type.Object({
		id: topicId,
		title: text(200),
		objective: text(500),
		prerequisiteIds: Type.Array(topicId, { maxItems: maxTopics - 1, uniqueItems: true }),
	}, { additionalProperties: false }), { minItems: 1, maxItems: maxTopics }),
}, { additionalProperties: false });

export const teachingPlanDecisionSchema = Type.Object({
	revision: Type.Integer({ minimum: 1, maximum: Number.MAX_SAFE_INTEGER }),
}, { additionalProperties: false });

export const teachingTopicSelectionSchema = Type.Object({ topicId }, { additionalProperties: false });

export type DiagnosticAssessment = Static<typeof diagnosticAssessmentSchema>;
export type TeachingPlanProposal = Static<typeof teachingPlanProposalSchema>;
export type DiagnosticState =
	| { status: "probing" }
	| { status: "finished"; answeredProbeCount: number; assessment: DiagnosticAssessment };
export type PendingTeachingPlan = TeachingPlanProposal & { revision: number };
export type TeachingTopicStatus = "pending" | "completed";
export type TeachingTopic = TeachingPlanProposal["topics"][number] & { status: TeachingTopicStatus };
export type ApprovedTeachingPlan = { revision: number; topics: TeachingTopic[] };
export type TeachingPlanState = {
	diagnostic: DiagnosticState;
	planRevision: number;
	pendingPlan?: PendingTeachingPlan;
	revisionRequested?: boolean;
	approvedPlan?: ApprovedTeachingPlan;
	activeTopicId?: string;
};

export function initialTeachingPlan(): TeachingPlanState {
	return { diagnostic: { status: "probing" }, planRevision: 0 };
}

export function finishDiagnostic(
	state: TeachingPlanState,
	assessment: DiagnosticAssessment,
	answeredProbeCount: number,
): TeachingPlanState {
	if (state.diagnostic.status !== "probing") throw new Error("The diagnostic is already finished");
	if (!Number.isSafeInteger(answeredProbeCount) || answeredProbeCount < 1) {
		throw new Error("An answered probe is required to finish the diagnostic");
	}
	if (!Value.Check(diagnosticAssessmentSchema, assessment)) throw new Error("Invalid diagnostic assessment");
	const { demonstratedKnowledge, gaps, uncertainty } = assessment;
	if (!demonstratedKnowledge.length && !gaps.length && !uncertainty.length) {
		throw new Error("Record at least one diagnostic observation");
	}
	return {
		...state,
		diagnostic: {
			status: "finished",
			answeredProbeCount,
			assessment: {
				demonstratedKnowledge: demonstratedKnowledge.map((value) => value.trim()),
				gaps: gaps.map((value) => value.trim()),
				uncertainty: uncertainty.map((value) => value.trim()),
			},
		},
	};
}

export function proposeTeachingPlan(state: TeachingPlanState, proposal: TeachingPlanProposal): TeachingPlanState {
	if (state.diagnostic.status !== "finished") throw new Error("Finish the diagnostic before proposing a plan");
	if (!Value.Check(teachingPlanProposalSchema, proposal)) throw new Error("Invalid teaching plan proposal");
	const topics = proposal.topics.map(({ id, title, objective, prerequisiteIds }) => ({
		id, title: title.trim(), objective: objective.trim(), prerequisiteIds: [...prerequisiteIds],
	}));
	const byId = new Map(topics.map((topic) => [topic.id, topic]));
	if (byId.size !== topics.length) throw new Error("Teaching topic IDs must be unique");

	const visiting = new Set<string>();
	const visited = new Set<string>();
	function visit(id: string): void {
		if (visited.has(id)) return;
		if (visiting.has(id)) throw new Error("Teaching prerequisites must be acyclic");
		const topic = byId.get(id);
		if (!topic) throw new Error(`Unknown teaching prerequisite: ${id}`);
		visiting.add(id);
		for (const prerequisiteId of topic.prerequisiteIds) visit(prerequisiteId);
		visiting.delete(id);
		visited.add(id);
	}
	for (const topic of topics) visit(topic.id);

	const revision = state.planRevision + 1;
	if (!Number.isSafeInteger(revision)) throw new Error("Teaching plan revision limit reached");
	const next = { ...state, planRevision: revision, pendingPlan: { revision, topics } };
	delete next.revisionRequested;
	return next;
}

function requirePendingPlan(state: TeachingPlanState, revision: number): PendingTeachingPlan {
	if (!state.pendingPlan || state.pendingPlan.revision !== revision) {
		throw new Error("This teaching plan revision is no longer pending");
	}
	return state.pendingPlan;
}

export function approveTeachingPlan(state: TeachingPlanState, revision: number): TeachingPlanState {
	const pendingPlan = requirePendingPlan(state, revision);
	const previous = new Map(state.approvedPlan?.topics.map((topic) => [topic.id, topic]));
	const topics = pendingPlan.topics.map((topic): TeachingTopic => {
		const old = previous.get(topic.id);
		return { ...topic, status: old && old.objective === topic.objective ? old.status : "pending" };
	});
	const next = { ...state, approvedPlan: { revision, topics } };
	delete next.pendingPlan;
	delete next.revisionRequested;
	const active = topics.find((topic) => topic.id === state.activeTopicId);
	if (!active || previous.get(active.id)?.objective !== active.objective || !prerequisitesMet(topics, active)) {
		delete next.activeTopicId;
	}
	return next;
}

export function cancelTeachingPlan(state: TeachingPlanState, revision: number): TeachingPlanState {
	requirePendingPlan(state, revision);
	const next = { ...state };
	delete next.pendingPlan;
	delete next.revisionRequested;
	return next;
}

function prerequisitesMet(topics: TeachingTopic[], topic: TeachingTopic): boolean {
	// A completed prerequisite can still depend on an objective that was reset by a revision.
	return topic.prerequisiteIds.every((id) => {
		const prerequisite = topics.find((candidate) => candidate.id === id);
		return prerequisite?.status === "completed" && prerequisitesMet(topics, prerequisite);
	});
}

function requireAvailableTopic(state: TeachingPlanState, id: string) {
	if (state.pendingPlan) throw new Error("Resolve the pending teaching plan before continuing");
	const { approvedPlan } = state;
	if (!approvedPlan) throw new Error("Approve a teaching plan before continuing");
	const { topics } = approvedPlan;
	const topic = topics.find((candidate) => candidate.id === id);
	if (!topic || topic.status === "completed" || !prerequisitesMet(topics, topic)) {
		throw new Error("This teaching topic is not available");
	}
	return { approvedPlan, topic };
}

export function selectTeachingTopic(state: TeachingPlanState, id: string): TeachingPlanState {
	const { topic } = requireAvailableTopic(state, id);
	return { ...state, activeTopicId: topic.id };
}

export function completeTeachingTopic(state: TeachingPlanState, id: string): TeachingPlanState {
	if (state.activeTopicId !== id) throw new Error("Only the active teaching topic can be completed");
	const { approvedPlan, topic } = requireAvailableTopic(state, id);
	const next: TeachingPlanState = {
		...state,
		approvedPlan: {
			...approvedPlan,
			topics: approvedPlan.topics.map((candidate) => candidate === topic ? { ...topic, status: "completed" } : candidate),
		},
	};
	delete next.activeTopicId;
	return next;
}
