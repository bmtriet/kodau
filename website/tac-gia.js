
const el=id=>document.getElementById(id),tabs=[...document.querySelectorAll('.switch button')],initial=el('info').innerHTML
tabs.forEach((b,i)=>b.onclick=()=>{
 tabs.forEach(c=>c.setAttribute('aria-pressed',b===c))
 el('n').textContent=(i?144:226)+' / 243'
 el('value').classList.toggle('unseen',i===1)
 el('info').innerHTML=i?'Với những câu giữ riêng khi học, <b>59,3%</b> khớp toàn bộ từ. So với ban đầu, 50 câu từ sai thành đúng và 19 câu từ đúng thành sai.':initial
})
el('count').oninput=e=>{const n=+e.target.value;el('num').textContent=n+' câu';el('prob').value=(100*(1-.99**n)).toFixed(1).replace('.',',')+'%'}
