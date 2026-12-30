// The build of pubspec.yaml in TestFlight, after tool/release/ios.sh has sent it:
//   node tool/release/testflight.js          only looks: is it there, who has which build
//   node tool/release/testflight.js test     writes "What to Test" of this build (the team has it at once)
//   node tool/release/testflight.js texts    also writes the notes for Apple and the description of the app
//   node tool/release/testflight.js submit   gives it to the public link and sends it to Apple's beta review
// All texts come from docs/testflight.md. Everything but looking needs a yes before.
const fs = require('fs'), path = require('path'), ask = require('./asc.js');
const root = path.resolve(__dirname, '../..'), step = process.argv[2], read = (f) => fs.readFileSync(path.join(root, f), 'utf8');
const number = read('pubspec.yaml').match(/^version: .*\+(\d+)/m)[1], md = read('docs/testflight.md');
const part = (h) => md.split(`\n## ${h}\n`)[1].split('\n## ')[0];
const flat = (t) => t.replace(/\n(?!\n|- )\s*/g, ' ').trim(); // the lines are wrapped only in the file
const both = (h) => Object.fromEntries([['ar', 'Arabic'], ['en', 'English']].map(([k, l]) => [k, flat(part(h).split(`**${l}**`)[1].split('\n**')[0])]));
const about = both('Beta App Description'), test = both('What to Test'), notes = flat(part('Beta App Review').split('- Notes: ')[1].split('\n- Encryption')[0]);
const pick = (o, locale) => locale.startsWith('ar') ? o.ar : o.en, say = (what, j) => console.log(what, j.data ? 'ok' : 'FAILED');

(async () => {
  if (step && !['test', 'texts', 'submit'].includes(step)) throw Error('test, texts or submit');
  const app = (await ask('apps?filter[bundleId]=com.rimal.rimal2')).data?.[0]?.id;
  if (!app) throw Error('this key does not see the app');
  let build, more;
  for (let i = 0; i < (step ? 40 : 1); i++) {
    const j = await ask(`builds?filter[app]=${app}&filter[version]=${number}&include=buildBetaDetail,betaBuildLocalizations`);
    [build] = j.data ?? [];
    more = j.included ?? [];
    if (build && build.attributes.processingState !== 'PROCESSING') break;
    if (step) await new Promise((f) => setTimeout(f, 15000));
  }
  const groups = (await ask(`apps/${app}/betaGroups?limit=20`)).data ?? [];
  if (!step) {
    for (const g of groups) {
      const b = await ask(`betaGroups/${g.id}/builds?limit=50&fields[builds]=version`), t = await ask(`betaGroups/${g.id}/betaTesters?limit=1`);
      console.log(g.attributes.isInternalGroup ? 'team:' : 'public link:', 'newest build', Math.max(0, ...(b.data ?? []).map((x) => +x.attributes.version)), '| testers', t.meta?.paging?.total);
    }
  }
  if (!build) return console.log(`build ${number} is not there (yet)`);
  const d = more.find((x) => x.type === 'buildBetaDetails')?.attributes, old = more.filter((x) => x.type === 'betaBuildLocalizations');
  console.log('build', number, build.attributes.processingState, d?.internalBuildState, d?.externalBuildState);
  if (!step) return console.log('"What to Test" is written:', old.map((x) => `${x.attributes.locale} ${pick(test, x.attributes.locale) === x.attributes.whatsNew?.trim() ? 'as in the file' : 'differs from the file'}`).join(', ') || 'no');
  if (step === 'submit') {
    const open = groups.filter((g) => !g.attributes.isInternalGroup);
    if (open.length !== 1) throw Error(`${open.length} public groups`);
    await ask(`betaGroups/${open[0].id}/relationships/builds`, { data: [{ type: 'builds', id: build.id }] });
    const j = await ask('betaAppReviewSubmissions', { data: { type: 'betaAppReviewSubmissions', relationships: { build: { data: { type: 'builds', id: build.id } } } } });
    return console.log('review:', j.data?.attributes.betaReviewState ?? 'not sent');
  }
  const pages = (await ask(`apps/${app}/betaAppLocalizations`)).data ?? [];
  if (step === 'texts') {
    const r = await ask(`apps/${app}/betaAppReviewDetail`);
    say('notes', await ask(`betaAppReviewDetails/${r.data.id}`, { data: { type: 'betaAppReviewDetails', id: r.data.id, attributes: { notes, demoAccountRequired: false } } }, 'PATCH'));
    for (const x of pages) say('description ' + x.attributes.locale, await ask(`betaAppLocalizations/${x.id}`, { data: { type: 'betaAppLocalizations', id: x.id, attributes: { description: pick(about, x.attributes.locale) } } }, 'PATCH'));
  }
  for (const { attributes: { locale } } of pages) {
    const x = old.find((y) => y.attributes.locale === locale), whatsNew = pick(test, locale);
    say('what to test ' + locale, x ? await ask(`betaBuildLocalizations/${x.id}`, { data: { type: 'betaBuildLocalizations', id: x.id, attributes: { whatsNew } } }, 'PATCH')
      : await ask('betaBuildLocalizations', { data: { type: 'betaBuildLocalizations', attributes: { locale, whatsNew }, relationships: { build: { data: { type: 'builds', id: build.id } } } } }));
  }
})().catch((e) => { console.log('stopped:', e.cause?.code ?? e.message); process.exit(1); });
