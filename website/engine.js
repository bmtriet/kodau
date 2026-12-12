// Demo only. No network, analytics or persistence.
const koDauDemo=(()=>{
const alphabet=['aáàảãạ','ăắằẳẵặ','âấầẩẫậ','eéèẻẽẹ','êếềểễệ','iíìỉĩị','oóòỏõọ','ôốồổỗộ','ơớờởỡợ','uúùủũụ','ưứừửữự','yýỳỷỹỵ']
const group=c=>alphabet.find(g=>g.includes(c?.toLowerCase()))
const plain=c=>group(c)?.[0]||c?.toLowerCase()
const like=(c,v)=>c===c.toUpperCase()?v.toUpperCase():v
const raw=s=>s.toLowerCase().normalize('NFD').replace(/\p{M}/gu,'').replace(/đ/g,'d')
function mark(a,t){
 let vs=[]
 for(let i=0;i<a.length;i++){
   let g=group(a[i]);if(!g)continue
   vs.push(i);a[i]=like(a[i],g[0])
 }
 if(!vs.length)return false
 if(vs.length>1 && /^(gi|qu)/i.test(a.join('')))vs.shift()
 let ix=vs.find(i=>'êơ'.includes(plain(a[i])))
 if(ix==null)ix=vs.length===1?vs[0]:vs.length===3?vs[1]:vs.at(-1)<a.length-1||['oa','oe','uy'].includes(vs.map(i=>plain(a[i])).join(''))?vs.at(-1):vs[0]
 a[ix]=like(a[ix],group(a[ix])[t]);return true
}
function word(s,telex){
 const a=[];let tone=0
 for(const ch of s){
   const c=ch.toLowerCase(),p=a.length-1,b=plain(a[p])
   let t=(telex?'zsfrxj':'012345').indexOf(c)
   if(t>=0&&a.some(group)){if(t===tone&&t){a.push(ch);tone=0}else tone=t;continue}
   if((telex?c==='d':c==='9')&&b==='d'){a[p]=like(a[p],'đ');continue}
   const rule=telex?({a:'aâ',e:'eê',o:'oô',w:'aăuưoơ'})[c]:({'6':'aâeêoô','7':'uưoơ','8':'aă'})[c]
   if(rule){
     let j=p
     if(!telex||c==='w')while(j>=0&& !group(a[j]))j--
     if(j>=0){
       let k=rule.indexOf(plain(a[j]))
       if(k>=0){
          if(k%2===1){a[j]=like(a[j],rule[k-1]);a.push(ch);continue}
          a[j]=like(a[j],rule[k+1])
          if(rule[k+1]==='ơ'&&plain(a[j-1])==='u'&&a[j-2]?.toLowerCase()!=='q')a[j-1]=like(a[j-1],'ư')
          continue
       }
     }
   }
   if(c==='o'&&b==='ư'&&tone)a.push(like(ch,'ơ'))
   else a.push(ch)
 }
 if(tone)mark(a,tone)
 return a.join('')
}
const lex=new Map()
const words='tôi bạn mình chúng ta tiếng việt nam yêu thích không dấu gõ thật đơn giản dễ dàng ngày hôm nay là đẹp trời quá nắng mưa đi làm ăn uống cùng với cà phê nhé một hai ba bốn năm sáu bảy tám chín mười ơi xin chào các mọi người khỏe như thế nào cảm ơn rất nhiều vì đã đến đây về nhà nhớ gửi giúp được thì có thể gặp lại hẹn mai mới muốn mua bán hàng cái bàn công việc học tập trường viết câu đúng đủ ý trọn đúng rồi thử chút này đang ở đâu lúc giờ sáng trưa chiều tối vui vẻ cũng còn và đang chạy bằng số chữ phần mềm bộ nhanh biết em anh chị mẹ bố gia đình mong tốt lành đặt xe đợi sách phát triển ứng dụng thật thông minh tính năng tuyệt vời nước làm sao khả năng sài gòn nội đà nẵng thành phố dễ thương nhất cách miễn phí thế giới ngôn ngữ phép chúc hạnh phúc khỏe mạnh thành công tuyệt vời được hỗ trợ dấu đồng nghiệp biển xanh thảo luận cuộc họp dự án cộng tác thuyết trình bữa cơm nghỉ ngơi vui lắm cần phải chuyển đổi hãy dùng trên máy tiền đừng quên nói nghe giọng gọi đầu tiên lời chép giữ nguyên văn bản'
for(const w of words.split(' ')) if(!lex.has(raw(w)))lex.set(raw(w),w)
const phrases=new Map()
for(const s of ('xin chào|chào bạn|cảm ơn bạn|bạn bè|bạn ơi|tôi muốn bán|bạn đi|họp với|họp team|trời đẹp|tôi đã|mình đã|anh đã|bạn đã|em đã|rất là|đi cùng|gõ thật|bạn có|thêm vào|tất cả|từ điển|bán hàng|bán xe|bán nhà|hẹn bạn|bán sách|cái bàn|mặt bàn|bàn gỗ|bàn phím|bàn làm việc|bàn ăn|trên bàn|bàn bạc|hôm nay|tối nay|tối qua|hôm qua|hôm kia|ngày mai|tiếng Việt|Việt Nam|Hà Nội|Sài Gòn|Đà Nẵng|thành phố Hồ Chí Minh|thế giới|cà phê|đi chơi|làm việc|một ngày|gõ không dấu|không dấu|thêm dấu|bộ gõ|chào mừng|bạn khỏe không|rất vui|chúng tôi|chúng ta|tiếng Anh|giữ nguyên|văn bản|gửi cho|làm cho|có thể|cho tôi|cho mình|làm ơn|bây giờ|hôm nay tôi|trời đẹp quá|ngày mới|kế hoạch|thời tiết|về nhà|nhớ bạn|của bạn|tự động|tự nhiên|gõ thử|đầu tiên|máy tính|tình yêu|tôi đi|tôi là|đi làm|đi học|tan làm|mấy giờ|phần mềm|đúng rồi|bạn tên gì|tên tôi là|trợ lý|tôi yêu|rất đẹp|xin lỗi|lâu rồi|giúp tôi|đi ăn|hẹn gặp lại|tạm biệt|cuối tuần|bánh mì|được không|chúc mừng|sinh nhật|tôi cần|anh yêu em|em yêu anh|mỗi ngày|chúc bạn|rất tốt|buổi sáng|bầu trời|ngày hôm nay|một chút|rất thích|không cần|đọc sách|là người|cho team|hôm nay mình|giờ rồi|gõ tiếng Việt|khi nào|tối mai').split('|'))phrases.set(raw(s),s.split(' '))
function restore(s){
 const parts=s.split(/(\p{L}+)/u)
 for(let i=1;i<parts.length;i+=2){
    if(!/^[a-z]+$/i.test(parts[i]))continue
    let found=false
    for(let n=4;n>1;n--){
      const seq=parts.slice(i,i+n*2-1).join('').toLowerCase().replace(/[ \t]+/g,' ')
      const phrase=phrases.get(seq)
      if(!phrase||phrase.length!==n)continue
      for(let j=0;j<n;j++)parts[i+j*2]=cased(parts[i+j*2],phrase[j])
      i+=(n-1)*2;found=true;break
    }
    if(!found){const m=lex.get(parts[i].toLowerCase());if(m)parts[i]=cased(parts[i],m)}
 }
 return parts.join('')
}
function cased(s,t){return s===s.toUpperCase()?t.toUpperCase():s[0]===s[0].toUpperCase()?t[0].toUpperCase()+t.slice(1):t}
return(s,m)=>m===0?restore(s):s.replace(/[\p{L}\d]+/gu,w=>word(w,m===2))
})()
