import {build} from 'esbuild';import {mkdir,readFile,writeFile,copyFile} from 'node:fs/promises';import {validateConfig} from '../live/config.mjs';
const config=validateConfig(process.env.MPBI_SUPABASE_URL,process.env.MPBI_SUPABASE_PUBLISHABLE_KEY);
const dir='dist/live';await mkdir(dir,{recursive:true});
await build({entryPoints:['live/app.mjs'],bundle:true,format:'esm',platform:'browser',minify:true,sourcemap:false,legalComments:'eof',outfile:dir+'/app.js',define:{'__MPBI_CONFIG__':JSON.stringify(config)}});
const html=(await readFile('live/index.html','utf8')).replace('%%API_ORIGIN%%',config.url);await writeFile(dir+'/index.html',html);await copyFile('live/live.css',dir+'/live.css');console.log('Built synthetic-only live client in dist/live/ (not deployed).');
