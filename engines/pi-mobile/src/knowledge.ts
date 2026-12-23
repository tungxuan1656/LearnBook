import { defineDoc } from "@earendil-works/pi-durable";
import type { StudySourceReference } from "./tools.js";

export type KnowledgeBookPin = {
	bookKey: string;
	importId: string;
	maxAllowedUnit: number;
	spoilerGuardEnabled: boolean;
};

export type KnowledgeOrigin = { sessionId: number; entryId: number };
export type KnowledgeLink = { type: "related" | "prerequisite"; targetId: string };
export type KnowledgeRecord = {
	id: string;
	origin: KnowledgeOrigin;
	label: string;
	summary: string;
	link?: KnowledgeLink;
	requiredPins: KnowledgeBookPin[];
	sources?: StudySourceReference[];
	unavailable?: true;
};

export const KNOWLEDGE_DOC_KIND = "learnbook.knowledge";
export const KnowledgeDoc = defineDoc<{ nextId: number; records: KnowledgeRecord[] }>({
	kind: KNOWLEDGE_DOC_KIND,
	version: 1,
	scope: "conversation",
	history: "latest",
	fork: "initial",
	initial: () => ({ nextId: 1, records: [] }),
	checkpointWhen: () => true,
});

export const MAX_KNOWLEDGE_RECORDS_PER_SESSION = 32;
export const MAX_KNOWLEDGE_RECORDS = 256;
const MAX_SUGGESTIONS = 3;
const MAX_REQUIRED_PINS = 5;

function boundedText(value: unknown, limit: number): string {
	if (typeof value !== "string" || !value.trim() || value.length > limit || /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f]/u.test(value)) {
		throw new Error("Invalid knowledge text");
	}
	return value.trim();
}

export function validKnowledgePins(pins: unknown): pins is readonly KnowledgeBookPin[] {
	if (!Array.isArray(pins) || pins.length > MAX_REQUIRED_PINS) return false;
	const keys = new Set<string>();
	for (const pin of pins) {
		if (!pin || typeof pin.bookKey !== "string" || !pin.bookKey.trim() || keys.has(pin.bookKey) ||
			typeof pin.importId !== "string" || !pin.importId.trim() ||
			!Number.isSafeInteger(pin.maxAllowedUnit) || pin.maxAllowedUnit < 0 ||
			typeof pin.spoilerGuardEnabled !== "boolean") return false;
		keys.add(pin.bookKey);
	}
	return true;
}

// The caller supplies the ID, committed origin and verified pins; [] asserts a verified bookless origin.
export function validKnowledgeOrigin(origin: KnowledgeOrigin | undefined): origin is KnowledgeOrigin {
	return Boolean(origin && Number.isSafeInteger(origin.sessionId) && origin.sessionId > 0 &&
		Number.isSafeInteger(origin.entryId) && origin.entryId > 0);
}

export function knowledgeOwner(id: unknown): number | undefined {
	if (typeof id !== "string" || id.length > 40) return undefined;
	const match = /^([1-9]\d*):([1-9]\d*)$/.exec(id);
	return match && Number.isSafeInteger(Number(match[1])) && Number.isSafeInteger(Number(match[2])) ? Number(match[1]) : undefined;
}

export function validateKnowledgeIds(ids: unknown): asserts ids is string[] {
	if (!Array.isArray(ids) || ids.length > MAX_SUGGESTIONS || new Set(ids).size !== ids.length ||
		[...ids].some((id) => knowledgeOwner(id) === undefined)) throw new Error("Invalid knowledge selection");
}

export function createKnowledgeRecord(
	id: string,
	origin: KnowledgeOrigin,
	requiredPins: readonly KnowledgeBookPin[],
	draft: { label: unknown; summary: unknown; link?: unknown },
	records: readonly KnowledgeRecord[],
): KnowledgeRecord {
	if (!id || id.length > 128 || /[^A-Za-z0-9_.:-]/.test(id) || records.some((record) => record.id === id)) {
		throw new Error("Invalid or duplicate knowledge ID");
	}
	const { sessionId, entryId } = origin;
	if (!validKnowledgeOrigin(origin) || !validKnowledgePins(requiredPins)) {
		throw new Error("Invalid knowledge provenance");
	}
	if (records.filter((record) => record.origin.sessionId === sessionId).length >= MAX_KNOWLEDGE_RECORDS_PER_SESSION) {
		throw new Error("Knowledge record limit reached for this session");
	}
	const label = boundedText(draft.label, 120);
	const summary = boundedText(draft.summary, 1_000);
	let link: KnowledgeLink | undefined;
	if (draft.link !== undefined) {
		const raw = draft.link as Partial<KnowledgeLink> | null;
		if (!raw || typeof raw !== "object" || Array.isArray(raw) || (raw.type !== "related" && raw.type !== "prerequisite") ||
			typeof raw.targetId !== "string" || !records.some((record) => record.id === raw.targetId)) {
			throw new Error("Invalid knowledge relationship");
		}
		link = { type: raw.type, targetId: raw.targetId };
	}
	return {
		id, origin: { sessionId, entryId }, label, summary, ...(link ? { link } : {}),
		requiredPins: requiredPins.map(({ bookKey, importId, maxAllowedUnit, spoilerGuardEnabled }) => ({
			bookKey, importId, maxAllowedUnit, spoilerGuardEnabled,
		})),
	};
}

export function exactPins(pins: readonly KnowledgeBookPin[] | undefined, books: readonly KnowledgeBookPin[] | undefined): boolean {
	return validKnowledgePins(pins) && validKnowledgePins(books) && pins.length === books.length &&
		pins.every((pin) => books.some((book) => book.bookKey === pin.bookKey && book.importId === pin.importId &&
			book.maxAllowedUnit === pin.maxAllowedUnit && book.spoilerGuardEnabled === pin.spoilerGuardEnabled));
}

export function knowledgeMatchesScope(record: { requiredPins: readonly KnowledgeBookPin[] }, books: readonly KnowledgeBookPin[]): boolean {
	return Array.isArray(record.requiredPins) && record.requiredPins.length === 0
		? validKnowledgePins(books) : exactPins(record.requiredPins, books);
}

function words(text: string): Set<string> {
	return new Set(text.normalize("NFKC").toLowerCase().match(/[\p{L}\p{M}\p{N}]+/gu) ?? []);
}

// Pass only records whose origins are still verified; exact turn pins are checked here.
export function suggestKnowledge<T extends KnowledgeRecord>(
	records: readonly T[],
	goal: string,
	books: readonly KnowledgeBookPin[],
): T[] {
	const goalWords = words(goal.slice(0, 1_000));
	if (!goalWords.size) return [];
	const eligible = records.filter((record) => knowledgeMatchesScope(record, books));
	const suggestions = eligible.map((record) => {
		const label = words(record.label);
		const summary = words(record.summary);
		let score = 0;
		for (const word of goalWords) score += label.has(word) ? 2 : summary.has(word) ? 1 : 0;
		return { record, score };
	}).filter(({ score }) => score > 0).sort((a, b) => b.score - a.score)
		.slice(0, MAX_SUGGESTIONS).map(({ record }) => record);
	for (const match of [...suggestions]) {
		for (const neighbor of eligible) {
			if (suggestions.length === MAX_SUGGESTIONS) return suggestions;
			if ((match.link?.targetId === neighbor.id || neighbor.link?.targetId === match.id) &&
				!suggestions.some(({ id }) => id === neighbor.id)) suggestions.push(neighbor);
		}
	}
	return suggestions;
}
