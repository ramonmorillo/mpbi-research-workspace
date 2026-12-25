// Minimal DOM shim checks rendering and interactions, not browser behavior or layout.
import assert from 'node:assert/strict';
class Stub {
 constructor(tag){this.tagName=tag;this.children=[];this._text='';this._value=undefined;this.style={};this.attributes={};this.checked=false}
 set textContent(x){this._text=String(x);this.children=[]}get textContent(){return this._text+this.children.map(c=>c.textContent??'').join('')}
 set value(x){this._value=String(x)}get value(){return this._value??this.children[0]?.value??''}
 append(...nodes){this.children.push(...nodes)} replaceChildren(...nodes){this._text='';this.children=nodes}
 setAttribute(k,v){this.attributes[k]=String(v)}focus(){} click(){this.onclick?.()}
}
globalThis.Node=Stub;const ids=Object.fromEntries(['notice','lang','dash','bank','evidence','scoring','vote','report','audit','roundLabel','reset','roundSelect','message','screen'].map(x=>[x,new Stub(x==='roundSelect'?'select':'div')]));
globalThis.document={documentElement:new Stub('html'),getElementById:id=>ids[id],createElement:tag=>new Stub(tag)};globalThis.confirm=()=>true;
const collect=(node,fn)=>[...(fn(node)?[node]:[]),...node.children.flatMap(n=>collect(n,fn))];
const find=(text,tag='button')=>{let b=collect(ids.screen,n=>n.tagName===tag&&n.textContent===text)[0];assert.ok(b,text);return b};
await import('../app.mjs');
assert.ok(ids.screen.textContent.includes('MPBI-CONSENSUS'));
ids.bank.click();assert.ok(ids.screen.textContent.includes('Banco de indicadores'));
find('Nuevo indicador').click();let inputs=collect(ids.screen,n=>n.tagName==='input'),areas=collect(ids.screen,n=>n.tagName==='textarea');inputs[0].value='FX-01';areas[0].value='Ejemplo sintético';areas[1].value='Synthetic example';find('Guardar nueva versión').click();assert.ok(ids.screen.textContent.includes('FX-01 · v1'));ids.evidence.click();assert.ok(ids.screen.textContent.includes('Matriz de evidencia y decisiones'));assert.ok(ids.screen.textContent.includes('S001'));assert.ok(ids.screen.textContent.includes('Registro de decisiones'));ids.scoring.click();assert.ok(ids.screen.textContent.includes('MPBI Scoring Lab'));assert.ok(ids.screen.textContent.includes('Sensibilidad a la ponderación'));find('Énfasis farmacológico (ejemplo)').click();assert.ok(ids.screen.textContent.includes('Pesos aplicados.'));
ids.dash.click();find('Cerrar ronda').click();assert.ok(ids.screen.textContent.includes('Panel de resultados'));assert.ok(ids.screen.textContent.includes('Mediana'));ids.report.click();assert.ok(ids.screen.textContent.includes('Flujo de participación'));assert.ok(ids.screen.textContent.includes('Informe Markdown'));ids.dash.click();find('Publicar feedback').click();find('Crear siguiente ronda').click();ids.bank.click();assert.ok(ids.screen.textContent.includes('Aplicar selección a borrador'));ids.lang.click();assert.ok(ids.screen.textContent.includes('Indicator bank'));console.log('DOM shim UI smoke passed (not browser QA)');
