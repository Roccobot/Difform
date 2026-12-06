// Exercise the candidate through Cloudflare before replacing the public document.
import {spawnSync} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {mkdtempSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {feedbackOf} from './feedback-name.mjs';

const {
  CLOUDFLARE_ACCOUNT_ID: account,
  CLOUDFLARE_API_TOKEN: token,
  FEEDBACK_SUPABASE_SECRET_KEY: storageKey,
  FEEDBACK_GITHUB_CLIENT_SECRET: githubSecret,
  ...browserEnv
} = process.env;
const python = process.argv[2];
if (!account || !token || !storageKey || !python) throw Error('Configurazione della prova cloud incompleta.');

const worker = feedbackOf(process.env).worker + '-check-' + randomBytes(9).toString('hex');
const config = 'cloud/feedback/wrangler.toml';
const wrangler = 'cloud/feedback/node_modules/.bin/wrangler';
const directory = mkdtempSync(join(tmpdir(), 'feedback-release-'));
const secrets = join(directory, 'secrets.json');
const sessionSecret = randomBytes(32).toString('hex');
let deployed = false;

function run(command, args, options = {}) {
  const result = spawnSync(command, args, {encoding:'utf8', stdio:'inherit', ...options});
  if (result.error) throw result.error;
  if (result.status !== 0) throw Error('Controllo del candidato interrotto: ' + command);
  return result.stdout;
}

try {
  // The candidate has a separate session key and can only open the synthetic owner's draft.
  // Nonexistent OAuth credentials prevent real users from signing in on the temporary host.
  writeFileSync(secrets, JSON.stringify({
    GITHUB_CLIENT_ID:'feedback-check',
    GITHUB_CLIENT_SECRET:'feedback-check',
    SUPABASE_SECRET_KEY:storageKey,
    SESSION_SECRET:sessionSecret,
  }), {mode:0o600});
  deployed = true;
  run(wrangler, ['deploy','--config',config,'--name',worker,'--var','OWNER_ID:0','--secrets-file',secrets]);
  const page = run(process.execPath, ['cloud/feedback/deploy-check.mjs',worker], {stdio:['ignore','pipe','inherit']}).trim();
  run(python, ['scripts/feedback-release-check.py',page], {
    env:{...browserEnv, FEEDBACK_RELEASE_SESSION:sessionSecret},
  });
} finally {
  rmSync(directory, {recursive:true, force:true});
  if (deployed) {
    // The exact name was generated for this run, so cleanup cannot hit the public Worker.
    const response = await fetch(`https://api.cloudflare.com/client/v4/accounts/${account}/workers/scripts/${worker}`, {
      method:'DELETE', headers:{Authorization:'Bearer '+token}, signal:AbortSignal.timeout(15000),
    }).catch(() => null);
    if (!response || (!response.ok && response.status !== 404)) {
      console.error('Rimozione del Worker temporaneo non confermata: ' + worker);
      process.exitCode = 1;
    }
  }
}
