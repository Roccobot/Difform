// The recovery without the GitHub CLI (feedback-read.mjs --prepare and --open), on a synthetic
// round: the key stays in the private folder until the round is open, and goes after.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdtempSync,readFileSync,writeFileSync,existsSync,statSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {seal} from '../cloud/feedback/feedback-transfer.mjs';

const tool=join(dirname(fileURLToPath(import.meta.url)),'feedback-read.mjs');
const base=mkdtempSync(join(tmpdir(),'difform-read-test-'));
try {
  const dir=join(base,'key'),output=join(base,'out','giro.json');
  const inputs=JSON.parse(execFileSync('node',[tool,'--prepare','--dir',dir,'--version','1.0'],{encoding:'utf8'}));
  assert.match(inputs.request_id,/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
  assert.equal(inputs.version,'1.0');
  // The workflow's `document` input: Difform's DF.
  assert.equal(inputs.document,'difform');
  assert.equal(statSync(join(dir,'key.pem')).mode & 0o777,0o600);
  const pem=Buffer.from(inputs.public_key,'base64').toString('utf8');
  const payload={schema:1,project:'Difform',version:'1.0',completed:'2026-10-06T00:00:00Z',notes:'Nota di prova',
    extra:{images:[{name:'prova.svg',type:'image/svg+xml',data:'data:image/svg+xml;base64,'+Buffer.from('<svg/>').toString('base64')},
      // The types of Bobina (2026-11-13): each file is named by its own extension, `.txt` for text/plain.
      ...[['text/plain','riga'],['application/json','{}'],['video/mp4','mp4']].map(([type,text])=>
        ({name:'prova',type,data:'data:'+type+';base64,'+Buffer.from(text).toString('base64')}))]}};
  const envelope=join(base,'envelope.json');
  // A wrong file keeps the key, so the opening can be retried.
  writeFileSync(envelope,JSON.stringify(seal(payload,pem,'00000000-0000-4000-8000-000000000000')));
  assert.throws(()=>execFileSync('node',[tool,'--open',envelope,'--dir',dir,'--output',output],{stdio:'pipe'}));
  assert(existsSync(join(dir,'key.pem')),'a failed opening must keep the key');
  writeFileSync(envelope,JSON.stringify(seal(payload,pem,inputs.request_id)));
  // A round written inside the key folder would be deleted with it: refused, and the key stays.
  assert.throws(()=>execFileSync('node',[tool,'--open',envelope,'--dir',dir,'--output',join(dir,'giro.json')],{stdio:'pipe'}));
  assert(existsSync(join(dir,'key.pem')),'an output inside the key folder must keep the key');
  execFileSync('node',[tool,'--open',envelope,'--dir',dir,'--output',output],{stdio:'pipe'});
  const round=JSON.parse(readFileSync(output,'utf8'));
  assert.equal(round.notes,'Nota di prova');
  assert.equal(round.extra.images[0].data,'[file allegato-1.svg]');
  assert.equal(readFileSync(join(dirname(output),'allegato-1.svg'),'utf8'),'<svg/>');
  assert.deepEqual(round.extra.images.slice(1).map(image=>image.data),['[file allegato-2.txt]','[file allegato-3.json]','[file allegato-4.mp4]']);
  assert.equal(readFileSync(join(dirname(output),'allegato-2.txt'),'utf8'),'riga');
  assert(!existsSync(dir),'the key must go once the round is open');
  // A round of another project does not open, even after a successful decryption (in Aomidori's
  // repo, the tool once refused a round of its second document for the opposite reason).
  const otherDir=join(base,'other'),otherOutput=join(base,'out-other','giro.json');
  const otherInputs=JSON.parse(execFileSync('node',[tool,'--prepare','--dir',otherDir],{encoding:'utf8'}));
  const otherPem=Buffer.from(otherInputs.public_key,'base64').toString('utf8');
  writeFileSync(envelope,JSON.stringify(seal({...payload,project:'Aomidori'},otherPem,otherInputs.request_id)));
  assert.throws(()=>execFileSync('node',[tool,'--open',envelope,'--dir',otherDir,'--output',otherOutput],{stdio:'pipe'}),
    'a round of another project must not open');
  assert(existsSync(join(otherDir,'key.pem')),'a refused round must keep the key');
  console.log('Recupero senza gh: preparazione, apertura, allegati, chiave cancellata e giro di un altro progetto rifiutato verificati.');
} finally { rmSync(base,{recursive:true,force:true}); }
