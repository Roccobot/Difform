// The number of a round of the feedback document, and the id of one of its tests: SemVer, written
// with two numbers when the patch is zero (`1.0`, `1.0.1`, `1.0-01`). One source for the Worker,
// the transfer service and the reader (scripts/feedback-read.mjs). A module of its own, with no
// imports, because the Worker cannot load feedback-transfer.mjs, which needs node:crypto.
// Author: Rocco Casadei, a.k.a. Roccobot
export const versionPattern=/^\d+\.\d+(?:\.\d+)?$/;
export const testIdPattern=new RegExp('^(?:'+versionPattern.source.slice(1,-1)+')-\\d+$');
