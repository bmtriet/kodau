const $=s=>document.querySelector(s), all=s=>[...document.querySelectorAll(s)]
const root=document.documentElement,reduce=matchMedia('(prefers-reduced-motion:reduce)')
const motion=$('#motion'),canvas=$('#dust'),ctx=canvas.getContext('2d'),intro=$('#intro')
let still=reduce.matches,onscreen=true,where=0,x=0,y=0,dx=0,dy=0,time=0,last=0,w,h,dpr,raf=0
const star=Array.from({length:510},()=>[Math.random(),Math.random(),Math.random(),Math.random()*6.28])
const motes=Array.from({length:1500},()=>[Math.random(),Math.random()**3*(Math.random()<.5?-1:1),Math.random(),Math.random()])
const keys=all('.key')
function size(){
 w=canvas.clientWidth;h=canvas.clientHeight;dpr=Math.min(devicePixelRatio||1,1.6)
 canvas.width=w*dpr;canvas.height=h*dpr;ctx.setTransform(dpr,0,0,dpr,0,0);paint()
}
function paint(){
 const t=time*.00055,small=w<=740,amp=small?h*.09:h*.206,level=small?.713:.722
 ctx.clearRect(0,0,w,h)
 const ribbon=(q,f)=>h*level+amp*(.62*Math.sin(q*5.8-.45+.24*Math.sin(t))+.18*Math.cos(q*11+t*.62)+.26*Math.sin(9*q+f*1.9+t*.38)+f*.31)+dy*14
 ctx.globalCompositeOperation='lighter'
 for(const [a,b,z,r] of star){
   const X=a*w+dx*z*24+Math.sin(r+t)*6,Y=b*h+dy*z*22+where*z*63+6*Math.cos(t+r)
   const k=z*z*1.3+.25
   ctx.globalAlpha=(.2+.7*z)*(.72+.28*Math.sin(t*3+r))*(X<w*.48&&Y<h*.66?.36:1)
   ctx.fillStyle=z>.86?'#ecdeff':r<3?'#b584ff':'#8788ff'
   ctx.beginPath();ctx.arc(X,Y,k,0,Math.PI*2);ctx.fill()
   if(z>.958){ctx.globalAlpha*=.44;ctx.fillRect(X-.45,Y-4.5,.9,9);ctx.fillRect(X-4.5,Y-.45,9,.9)}
 }
 const grad=ctx.createLinearGradient(0,0,w,0)
 ;['#785bff','#5258fa','#9360ff','#a749ff','#f66cea'].forEach((c,i)=>grad.addColorStop(i/4,c))
 ctx.strokeStyle=grad
 for(let n=-26;n<=26;n++){
   let f=n/26
   ctx.beginPath()
   for(let j=-.01;j<=1.02;j+=.005)ctx.lineTo(j*w,ribbon(j,f))
   ctx.globalAlpha=.085+.115*(1-Math.abs(f));ctx.lineWidth=.7;ctx.stroke()
   if(n%13===0){ctx.lineWidth=11;ctx.globalAlpha=.046;ctx.stroke();ctx.lineWidth=38;ctx.globalAlpha=.023;ctx.stroke()}
 }
 ctx.fillStyle=grad
 for(const [a,f,z,r] of motes){
    let q=(a+t*.016*(r+.3))%1,X=q*w,Y=ribbon(q,f*.78)+f*amp*(.76*r)+Math.sin(z*6+t*2)*6
    ctx.globalAlpha=z*(.27+.69*r);ctx.fillRect(X,Y,1.75*z+.5,1.75*z+.5)
 }
 ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over'
 keys.forEach((key,j)=>{
   const depth=[1,1.8,-1.45][j],az=still?0:Math.sin(t*2.1+j*2)
   key.style.transform='translate3d('+(dx*14*depth+az*3)+'px,'+(dy*12*depth+az*7+where*depth*34)+'px,0) rotate('+(az*1.6+dx*depth*2)+'deg)'
 })
}
function frame(now){
 raf=0;if(still||!onscreen||document.hidden||$('dialog[open]'))return
 if(now-last>32){time+=Math.min(50,now-last);last=now;dx+=(x-dx)*.07;dy+=(y-dy)*.07;where+=(Math.min(1,scrollY/h)-where)*.09;paint()}
 raf=requestAnimationFrame(frame)
}
function run(){if(!raf&&!still&&onscreen)raf=requestAnimationFrame(frame)}
new IntersectionObserver(([e])=>{onscreen=e.isIntersecting;run()}).observe(intro)
addEventListener('pointermove',e=>{x=e.clientX/innerWidth-.5;y=e.clientY/innerHeight-.5},{passive:true})
document.addEventListener('visibilitychange',run)
new ResizeObserver(size).observe(canvas)
const box=$('#type'),out=$('#result'),cursor=$('#caret'),board=$('.board'),modes=all('.switch button:not(#chep-loi)')
let composingWord=null
let mode=0,loop=0,reset=0,step=0,sample=0,custom=false,lit
const sets=[['Toi yeu tieng Viet','Hom nay troi dep qua','Hen ban di ca phe','Toi di lam va review code','Chao ban, toi muon ban cai ban'],['tie6ng1 Vie6t5','To6i ye6u tie6ng1 Vie6t5','Xin cha2o ba5n','Bo65 go4 tie6ng1 Vie6t5'],['tieengs Vieetj','Tooi yeeu tieengs Vieetj','Xin chaof banj','Booj gox tieengs Vieetj']]
const hints=['Thử “xin chao Viet Nam” hoặc nhập câu của bạn. Vốn từ mẫu có giới hạn.','Gõ tie6ng1 Vie6t5 để viết “tiếng Việt”.','Gõ tieengs Vieetj để viết “tiếng Việt”.']
const measurer=document.createElement('canvas').getContext('2d')
function redraw(){
 if(showingVoice)return
 box.style.height='auto';box.style.height=box.scrollHeight+'px'
 out.textContent=mode?'':box.value?koDauDemo(box.value,0):'…'
 let s=getComputedStyle(box)
 measurer.font=s.fontWeight+' '+s.fontSize+' '+s.fontFamily
 let l=measurer.measureText(box.value).width+(parseFloat(s.letterSpacing)||0)*box.value.length
 cursor.style.left=l+'px';cursor.hidden=still||custom||l>box.clientWidth-3
}
function light(c){
 lit?.classList.remove('lit')
 lit=all('.row span').find(k=>k.textContent===c?.toUpperCase())
 if(!still)lit?.classList.add('lit')
 clearTimeout(reset);reset=setTimeout(()=>lit?.classList.remove('lit'),170)
}
function stop(){clearTimeout(loop);cursor.hidden=true;lit?.classList.remove('lit')}
function play(first=false){
 if(showingVoice)return
 stop();custom=false;composingWord=null
 const str=sets[mode][sample];step=first||still?str.length:0
 function write(){
  const prefix=str.slice(0,step)
  box.value=mode?koDauDemo(prefix,mode):prefix
  redraw()
  if(still)return
  if(step>0&&!first)light(str[step-1])
  if(step++<str.length)loop=setTimeout(write,mode?175:90)
  else loop=setTimeout(next,4300)
 }
 write()
}
function next(){sample=(sample+1)%sets[mode].length;play()}
const voiceTab=$('#chep-loi'),voiceDemo=$('#voice-demo'),voiceClip=$('#voice-demo video')
const phrases=[$('#transcript').textContent,'Mở ClipBo.','Gửi em bản thiết kế koDau nhé.']
let showingVoice=true,phrase=0
function switchToVoice(voice){
 stop()
 showingVoice=voice
 voiceTab.setAttribute('aria-pressed',voice)
 voiceDemo.hidden=!voice
 $('#typing-demo').hidden=voice
 if(voice)modes.forEach(b=>b.setAttribute('aria-pressed',false))
 runAura()
}
function change(m){
 switchToVoice(false)
 mode=m;sample=0;composingWord=null
 $('.editor').classList.toggle('inline-mode',m!==0)
 $('.editor label').firstChild.textContent=m?'Gõ trực tiếp ':'Bạn gõ '
 modes.forEach((b,i)=>b.setAttribute('aria-pressed',m===i))
 $('#tip').textContent=hints[m]
 board.replaceChildren()
 for(const row of [...(m===1?['1234567890']:[]),'QWERTYUIOP','ASDFGHJKL','ZXCVBNM']){
  let r=document.createElement('div');r.className='row'
  for(const c of row){let k=document.createElement('span');k.textContent=c;r.append(k)}
  board.append(r)
 }
 if(custom){redraw()}else play(m===0)
}
modes.forEach((b,i)=>b.onclick=()=>change(i))
voiceTab.onclick=()=>switchToVoice(true)
$('#replay').onclick=()=>{
 if(!showingVoice)return next()
 phrase=(phrase+1)%phrases.length
 voiceClip.currentTime=0
 runAura()
}
function enter(){
 if(!custom){stop();custom=true;box.select()}
}
box.onfocus=()=>{if(!custom){enter();requestAnimationFrame(()=>box.select())}}
// Keep keystrokes only for the current word. Never replay text pasted or
// committed by an OS input method, or convert the rest of an edited sentence.
function composeAtCaret(e){
 const prior=composingWord
 composingWord=null
 if(!mode||e.isComposing||e.inputType!=='insertText'||!e.data||!/^[a-z0-9]$/i.test(e.data))return
 const end=box.selectionStart
 if(end!==box.selectionEnd||box.value[end-1]!==e.data)return
 const before=box.value.slice(0,end-1)
 const word=before.match(/[\p{L}\p{M}\d]+$/u)?.[0]||''
 const start=before.length-word.length
 const continued=prior&&prior.start===start&&prior.rendered===word
 const raw=(continued?prior.raw:word)+e.data
 const rendered=koDauDemo(raw,mode)
 if(rendered!==word+e.data)box.setRangeText(rendered,start,end,'end')
 composingWord={start,raw,rendered}
}
box.oncompositionstart=()=>{composingWord=null}
box.onblur=()=>{composingWord=null}
box.oninput=e=>{stop();custom=true;composeAtCaret(e);redraw();light(e.data?.slice(-1))}
$('#try').onclick=e=>{e.preventDefault();if(showingVoice)change(0);$('#go-thu').scrollIntoView({block:'center'});box.focus({preventScroll:true});box.select()}
box.onkeydown=e=>{if(e.key==='Escape'){box.blur();play(true)}}
window.addEventListener('resize',redraw)
document.fonts.ready.then(redraw)
const aura=$('#dictate video')
const visibleVideos=new Set()
const observer=new IntersectionObserver(entries=>{
 for(const e of entries){
  if(e.isIntersecting)visibleVideos.add(e.target)
  else visibleVideos.delete(e.target)
 }
 runAura()
})
function renderTranscript(){
 const ready=still||voiceClip.error||voiceClip.currentTime>=4.1
 const text=ready?phrases[phrase]:'Đang nghe…'
 const result=$('#transcript')
 if(result.textContent!==text)result.textContent=text
 result.classList.toggle('listening',!ready)
}
voiceClip.ontimeupdate=()=>{
 // Leave the finished sentence on screen long enough to read it.
 const rate=voiceClip.currentTime>=4.1 ? 0.35 : 1
 if(voiceClip.playbackRate!==rate)voiceClip.playbackRate=rate
 renderTranscript()
}
voiceClip.onerror=renderTranscript
function runAura(){
 renderTranscript()
 for(const video of [voiceClip,aura]){
  if(still||document.hidden||$('dialog[open]')||!visibleVideos.has(video)||
     (video===voiceClip?!showingVoice:$('#dictate').hidden)){
   video.pause()
  }else{
   video.loop=true
   video.play().catch(e=>{
    if(video===voiceClip&&e.name!=='AbortError'){
     $('#transcript').textContent=phrases[phrase]
     $('#transcript').classList.remove('listening')
    }
   })
  }
 }
}
observer.observe(voiceClip)
observer.observe(aura)
document.addEventListener('visibilitychange',runAura)
function update(){
 root.classList.toggle('static',still)
 motion.title=still?'Bật chuyển động':'Dừng chuyển động';motion.setAttribute('aria-label',motion.title)
 motion.querySelector('use').setAttribute('href',still?'#play':'#pause')
 if(still){dx=dy=where=time=0;stop();paint()}else run()
 if(!custom)play(true);runAura()
}
motion.onclick=()=>{still=!still;update()}
reduce.onchange=e=>{still=e.matches;update()}
function openTab(hash){
 if(hash==='#go-thu'&&showingVoice)change(0)
 if(hash==='#chep-loi'&&!showingVoice)switchToVoice(true)
}
for(const link of all('nav a'))link.onclick=()=>openTab(link.hash)
addEventListener('hashchange',()=>openTab(location.hash))
size();openTab(location.hash);update()
const menu=$('#menu'),burger=$('#burger')
function menuOpen(show){menu.classList.toggle('open',show);burger.setAttribute('aria-expanded',show)}
burger.onclick=()=>menuOpen(!menu.classList.contains('open'))
document.addEventListener('click',e=>{if(!burger.contains(e.target))menuOpen(false)})
document.addEventListener('keydown',e=>{if(e.key==='Escape')menuOpen(false)})
all('#choices button').forEach(btn=>btn.onclick=()=>{
 for(const b of all('#choices button')){
   b.setAttribute('aria-expanded',b===btn);document.getElementById(b.getAttribute('aria-controls')).hidden=b!==btn
 }
 runAura()
})
const clip=$('#movie video')
function seek(s){clip.currentTime=Number(s);clip.play().catch(()=>{})}
function show(dialog){dialog.showModal();stop();runAura()}
all('[data-film]').forEach(b=>b.onclick=()=>{show($('#movie'));seek(b.dataset.film||0)})
all('[data-install]').forEach(b=>b.onclick=()=>show($('#setup')))
all('[data-seek]').forEach(b=>b.onclick=()=>seek(b.dataset.seek))
clip.ontimeupdate=()=>{const bs=all('[data-seek]');bs.forEach((b,i)=>b.classList.toggle('active',clip.currentTime>=+b.dataset.seek&&(!bs[i+1]||clip.currentTime<+bs[i+1].dataset.seek)))}
all('dialog').forEach(d=>{
 d.querySelector('.close').onclick=()=>d.close()
 d.onclick=e=>{if(e.target===d){let r=d.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)d.close()}}
 d.onclose=()=>{clip.pause();run();runAura();if(!custom)play(true)}
})
const entry=new IntersectionObserver(items=>items.forEach(e=>{if(e.isIntersecting){e.target.classList.add('visible');entry.unobserve(e.target)}}))
all('.reveal').forEach(el=>entry.observe(el))

function downloadPanel(){
 if(location.hash==='#tai-ve'&&!$('dialog[open]'))show($('#setup'))
}
addEventListener('hashchange', downloadPanel)
$('#setup').addEventListener('close',()=>{
 if(location.hash==='#tai-ve')history.replaceState(null,'',location.pathname+location.search)
})
downloadPanel()
