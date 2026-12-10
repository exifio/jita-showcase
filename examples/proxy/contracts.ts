/**
 * Showcase excerpt: proxy request/response contract (version 1).
 * The server validates strictly; unknown IDs and out-of-list topics are rejected or dropped.
 */

export const API_VERSION = 1 as const

export type RequestKind = "openQuestion" | "routeSummary" | "tripQuery"

export type Fact = { id: string; text: string }

export type OpenQuestionRequest = {
  version: typeof API_VERSION
  kind: "openQuestion"
  question: string
  topics: string[]
  facts: Fact[]
}

export type RouteSummaryRequest = {
  version: typeof API_VERSION
  kind: "routeSummary"
  facts: Fact[]
  maxSelections: number
}

export type TripQueryRequest = {
  version: typeof API_VERSION
  kind: "tripQuery"
  text: string
  now: string
}

export type ProxyRequest = OpenQuestionRequest | RouteSummaryRequest | TripQueryRequest

export type OpenQuestionResponse = {
  version: typeof API_VERSION
  topic: string
  factIDs: string[]
}

export type RouteSummaryResponse = {
  version: typeof API_VERSION
  factIDs: string[]
}

export type TripQueryTime = {
  hour: number
  minute: number
  dayOffset: number
  meridiem: "am" | "pm" | null
}

export type TripQueryResponse = {
  version: typeof API_VERSION
  time: TripQueryTime | null
  basis: "arrival" | "departure" | null
  preference: "lessWalking" | "fewerTransfers" | "fastest" | null
  emptyFields: Array<"destination" | "time" | "basis" | "meridiem">
}

/** Route summary IDs are re-sorted server-side: last → appointment → arrival → transfers → walk */
export const ROUTE_SUMMARY_PRIORITY = [
  "last",
  "appointment",
  "arrival",
  "transfers",
  "walk",
] as const