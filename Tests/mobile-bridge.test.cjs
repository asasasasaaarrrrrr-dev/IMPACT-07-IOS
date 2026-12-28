const fs=require('fs'),vm=require('vm'),assert=require('assert/strict');
class Element {
 constructor(id=''){this.id=id;this.style={};this.children=[];this.dataset={};this.hidden=false;this.input={value:100};this.classList={add(){},remove(){},toggle(){}}}
 append(...nodes){this.children.push(...nodes)}
 insertBefore(el){this.children.push(el)}
 addEventListener(){}
 querySelector(s){return this.input}
 querySelectorAll(){return []}
 getBoundingClientRect(){return {left:20,top:50,right:80,bottom:100,width:60,height:50}}
 remove(){}
 setPointerCapture(){}
}
const elements=new Map(), get=id=>{if(!elements.has(id)){let e=new Element(id);e.parentElement=new Element();elements.set(id,e)}return elements.get(id)};
const messages=[],store=new Map(),keys=new Set(),cfg={cap:0};
let saved, loaded, now=0;
const ctx={
 console,JSON,Math,Number,Object,Array,Set,Map,innerWidth:844,innerHeight:390,window:{webkit:{messageHandlers:{impact:{postMessage:x=>messages.push(x)}}},addEventListener(){}},
 document:{head:new Element(),body:new Element(),createElement:()=>new Element()},
 localStorage:{getItem:k=>store.get(k)??null,setItem:(k,v)=>store.set(k,v)}, $:get,getComputedStyle:()=>({paddingLeft:'0',paddingRight:'0',paddingTop:'0',paddingBottom:'0'}),
 performance:{now:()=>now},requestAnimationFrame:fn=>fn(),navigator:{getGamepads:()=>[]},KeyboardEvent:class{constructor(type,opts){Object.assign(this,opts,{type})}},
 cfg,locked:false,oldLock:false,panel:{open:false,close(){this.open=false}},mobile:true,touchLayout(){},running(v){ctx.locked=v},start:{disabled:false,click(){ctx.locked=true}},
 train:false,roof:false,npcMode:false,mapID:"city",movieCut:false,keys,fingers:new Map(),axis:{x:0,z:0},yaw:0,pitch:0,lastLook:0,world:{time:0},clamp:(v,a)=>Math.max(-a,Math.min(a,v)),savePrefs(){saved=cfg.cap},options07(){},last:0,stamp:0,count:0,weapon:0,held:false,ads:false,prepared:false,ride:false,throwing:false,delay:0,shoot(){},equip(i){ctx.weapon=i},onkeydown(e){keys.add(e.code)},onkeyup(e){keys.delete(e.code)},respawn:false,toss(){},play(){},railReach(){},closeMenu(){ctx.panel.open=false}
};
cfg.sense=1;vm.createContext(ctx);const html=fs.readFileSync(require('path').join(__dirname,'../IMPACT07/Web/index.html'),'utf8');const begin=html.indexOf('// IMPACT / 07: mobile controls, native shell bridge, gamepad and save slots.');const end=html.indexOf('\ntick(last)',begin);assert(begin>=0&&end>begin);vm.runInContext(html.slice(begin,end),ctx);
ctx.snapshot=()=>({mapID:"city",items:[1,2]});ctx.restoreScene=x=>{loaded=x};
const api=ctx.window.impactNative07;
assert.equal(messages[0].type,'ready');
api.settings({cap:120});assert.equal(cfg.cap,120);assert.equal(saved,120);
api.settings({cap:1000});assert.equal(cfg.cap,120);
assert.match(api.scene('save',2),/сохранена/);assert.match(api.scene('load',2),/загружена/);assert.deepEqual(loaded,{mapID:'city',items:[1,2]});
assert.match(api.scene('load',1),/пуст/);assert.match(api.scene('save',4),/Некорректный/);
api.editHUD();assert.equal(vm.runInContext('editorOpen',ctx),true);
vm.runInContext('hudLayout.fire={x:.05,y:-.04,s:1.15};applyHUD();finishHUD(true)',ctx);
assert.deepEqual(JSON.parse(store.get('impact07.hud.v2')).fire,{x:.05,y:-.04,s:1.15});
api.editHUD();vm.runInContext('hudLayout.fire.x=.45;finishHUD(false)',ctx);assert.equal(vm.runInContext('hudLayout.fire.x',ctx),.05);
api.resume();ctx.locked=true;now=100;
let b=Array(16).fill(0);b[0]=1;api.controller({axes:[.75,-.5,.4,0],buttons:b});vm.runInContext('pollController07(100)',ctx);
assert(ctx.axis.x>.6);assert(ctx.axis.z<0);assert(keys.has('Space'));
now=120;b[0]=0;api.controller({axes:[0,0,0,0],buttons:b});vm.runInContext('pollController07(120)',ctx);assert(!keys.has('Space'));assert.equal(ctx.axis.x,0);
now=130;b[9]=1;api.controller({axes:[0,0,0,0],buttons:b});vm.runInContext('pollController07(130)',ctx);assert.equal(ctx.locked,false);assert.equal(messages.at(-1).type,'menu');
api.resume();assert.equal(ctx.locked,true);
console.log('PASS: FPS whitelist, 3 save/load slots, HUD commit/cancel, gamepad analog movement, jump and pause/resume.');
