// The document this service serves: Difform's DF, cloned from Aomidori's on 2026-11-29 (Diorama),
// with its own Worker, bucket, tables and functions in the Supabase project the DFs share.
// FEEDBACK_NAME, a variable of wrangler.toml, picks it; the table keeps room for a second document
// (another edition of the app) without a second copy of the code.
// Every name of the service derives from it here and nowhere else: the Worker and the bucket
// (difform-feedback), the database's tables and functions (difform_feedback_*), the project a
// draft must name, and the page /feedback serves.
// Author: Rocco Casadei, a.k.a. Roccobot
// The product, for the names one value serves for all its documents: the session cookies, the
// User-Agent toward GitHub, the data bound to a transfer's encryption, the scratch folder of an
// export. The value must not change: another one logs every reader out and leaves the transfers
// already encrypted unreadable. The shared code of .memo/df/ in the hub reads it from here.
export const PRODUCT = 'Difform';
export const PRODUCT_KEY = PRODUCT.toLowerCase();

export const FEEDBACKS = {
  'difform': {project: 'Difform', page: 'feedback'},
};

export function feedbackOf(env = {}) {
  const name = env.FEEDBACK_NAME || 'difform';
  if (!Object.hasOwn(FEEDBACKS, name)) throw Error('Documento di feedback sconosciuto.');
  const {project, page} = FEEDBACKS[name];
  return {name, project, page, worker: name + '-feedback', bucket: name + '-feedback', sql: name.replace(/-/g, '_') + '_feedback'};
}

// The setup script of a document: supabase-setup.sql, with its names. With one document the script
// comes back as it is; a second document would get its copy from here, as Android's in Aomidori.
export function setupFor(script, name) {
  const {bucket, sql, project} = feedbackOf({FEEDBACK_NAME: name});
  return script.replaceAll('difform_feedback', sql).replaceAll('difform-feedback', bucket)
    // The save function refuses a draft of another project.
    .replace("is distinct from 'Difform'", `is distinct from '${project}'`);
}
