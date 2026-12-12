(() => {
 const link='https://kodau.mttp.com.vn/agent.txt'
 const request='Hãy giúp tôi cài koDau trên Mac theo hướng dẫn sau.\n'+link+'\nHãy hỏi trước khi tải và mở bộ cài beta. Sau đó hỏi tôi muốn dùng Gemini hay gõ ngoại tuyến. Tôi sẽ tự nhập khóa trong koDau.'
 const preview=document.querySelector('#request-text')
 if(preview)preview.textContent=request
 for(const button of document.querySelectorAll('[data-copy]')){
  button.onclick=async()=>{
   const status=button.closest('.agent-card').querySelector('.copy-state')
   const payload=button.dataset.copy==='link'?link:request
   try{
    await navigator.clipboard.writeText(payload)
    status.textContent='Đã chép. Dán vào chat với agent bằng ⌘V.'
   }catch{
    const field=document.createElement('textarea')
    field.value=payload
    field.readOnly=true
    field.rows=payload===link?2:6
    field.setAttribute('aria-label','Nội dung để sao chép')
    status.replaceChildren('Trình duyệt chặn sao chép. Chọn và sao chép nội dung bên dưới.',field)
    field.focus()
    field.select()
   }
  }
 }
 const choices=document.querySelectorAll('.agent-choice button')
 for(const choice of choices)choice.onclick=()=>{
  for(const other of choices){
   other.setAttribute('aria-pressed',String(choice===other))
   document.getElementById(other.getAttribute('aria-controls')).hidden=choice!==other
  }
  document.getElementById('choose-hint').hidden=true
  document.getElementById('agent-test').hidden=choice.getAttribute('aria-controls')==='offline'
 }
})()
