/* CHRISTMAS SALE ADD-ON: START */
(function(){
"use strict";
const getBridge=()=>window.__GLAdminSaleBridge;
let products=[],loaded=false;
const $=s=>document.querySelector(s);
const esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const localValue=value=>{if(!value)return"";const d=new Date(value);if(!Number.isFinite(d.getTime()))return"";d.setMinutes(d.getMinutes()-d.getTimezoneOffset());return d.toISOString().slice(0,16)};
function showProducts(selected=[]){
 const box=$("#xsaleAdminProducts");if(!box)return;
 const set=new Set((selected||[]).map(String));
 box.innerHTML=products.map(p=>'<label class="xsale-admin-product"><input type="checkbox" data-xsale-product-check value="'+esc(p.id)+'" '+(set.has(String(p.id))?'checked':'')+'><span><b>'+esc(p.name)+'</b><br><small>'+esc(p.category||"")+' · ₦'+Number(p.sale_price??p.price??0).toLocaleString("en-NG")+'</small></span></label>').join("")||'<p class="small">No active products found.</p>';
}
function fill(row){
 const cfg=row?JSON.parse(row.body||"{}"):{};
 $("#xsaleAdminEnabled").checked=!!(row?.active&&cfg.enabled);
 $("#xsaleAdminTitle").value=row?.title||"";
 $("#xsaleAdminEyebrow").value=cfg.eyebrow||"";
 $("#xsaleAdminDescription").value=cfg.description||"";
 $("#xsaleAdminTicker").value=cfg.ticker_text||"";
 $("#xsaleAdminPoster").value=cfg.poster_url||"";
 $("#xsaleAdminStart").value=localValue(cfg.start_at);
 $("#xsaleAdminEnd").value=localValue(cfg.end_at);
 $("#xsaleAdminDiscount").value=cfg.discount_percent??"";
 showProducts(cfg.product_ids||[]);
 const preview=$("#xsaleAdminPreview");
 if(preview){preview.innerHTML=cfg.poster_url?'<img src="'+esc(cfg.poster_url)+'" alt="Christmas sale poster preview"><span class="small">Current poster</span>':""}
}
async function load(){
 const b=getBridge();if(!b?.db)return;
 const [p,r]=await Promise.all([
  b.db.from("products").select("id,name,category,price,sale_price,active").eq("active",true).order("name"),
  b.db.from("content_blocks").select("key,title,body,active").eq("key","christmas_sale").maybeSingle()
 ]);
 if(p.error){b.notify("Could not load sale products: "+p.error.message,"error");return}
 products=p.data||[];showProducts([]);
 if(r.error&&r.error.code!=="PGRST116"){b.notify("Could not load Christmas sale settings: "+r.error.message,"error");return}
 if(r.data){try{fill(r.data)}catch(e){b.notify("The saved Christmas sale settings could not be read. Save the form again to replace them.","error")}}
 else fill(null);
 loaded=true;
}
function bind(){
 const form=$("#xsaleAdminForm");if(!form||form.dataset.bound)return;form.dataset.bound="1";
 $("#xsaleAdminSearch").addEventListener("input",e=>{
  const q=e.target.value.toLowerCase();
  document.querySelectorAll(".xsale-admin-product").forEach(el=>{el.hidden=!el.textContent.toLowerCase().includes(q)});
 });
 form.addEventListener("submit",async e=>{
  e.preventDefault();const b=getBridge();if(!b?.db)return;
  const enabled=$("#xsaleAdminEnabled").checked,title=$("#xsaleAdminTitle").value.trim();
  const startRaw=$("#xsaleAdminStart").value,endRaw=$("#xsaleAdminEnd").value;
  const discount=Number($("#xsaleAdminDiscount").value);
  const ids=[...document.querySelectorAll("[data-xsale-product-check]:checked")].map(x=>x.value);
  let poster=$("#xsaleAdminPoster").value.trim(),file=$("#xsaleAdminPosterFile").files?.[0]||null;
  if(enabled&&(!title||!startRaw||!endRaw||!Number.isFinite(discount)||discount<=0||discount>=100||!ids.length||(!poster&&!file))){b.notify("To publish the sale, add a title, poster, start/end dates, a discount between 1 and 99, and at least one product.","error");return}
  const start=new Date(startRaw),end=new Date(endRaw);
  if(enabled&&(!Number.isFinite(start.getTime())||!Number.isFinite(end.getTime())||end<=start)){b.notify("The sale end date must be later than its start date.","error");return}
  const saveButton=form.querySelector('button[type="submit"]');saveButton.disabled=true;saveButton.textContent="Saving Christmas sale…";
  try{
   if(file){
    if(!file.type.startsWith("image/"))throw new Error("The poster must be an image file.");
    if(file.size>10*1024*1024)throw new Error("Please use a poster image smaller than 10 MB.");
    const safe=file.name.toLowerCase().replace(/[^a-z0-9._-]/g,"-"),path="christmas-sale/"+Date.now()+"-"+crypto.randomUUID()+"-"+safe;
    const upload=await b.db.storage.from("media").upload(path,file,{contentType:file.type,upsert:false});
    if(upload.error)throw upload.error;
    poster=b.db.storage.from("media").getPublicUrl(path).data.publicUrl;
    $("#xsaleAdminPoster").value=poster;
   }
   if(poster&&!/^https?:\/\//i.test(poster))throw new Error("Poster URL must begin with https:// or http://.");
   const cfg={
    enabled,poster_url:poster,eyebrow:$("#xsaleAdminEyebrow").value.trim(),
    description:$("#xsaleAdminDescription").value.trim(),ticker_text:$("#xsaleAdminTicker").value.trim(),
    start_at:startRaw?start.toISOString():null,end_at:endRaw?end.toISOString():null,discount_percent:discount,product_ids:ids
   };
   const {error}=await b.db.from("content_blocks").upsert({key:"christmas_sale",title,body:JSON.stringify(cfg),active:enabled,updated_at:new Date().toISOString()});
   if(error)throw error;
   b.notify(enabled?"Christmas sale saved and published.":"Christmas sale saved but disabled.","ok");
   $("#xsaleAdminPosterFile").value="";
   await load();
  }catch(err){b.notify(err.message||"Could not save Christmas sale settings.","error")}
  finally{saveButton.disabled=false;saveButton.textContent="Save Christmas sale"}
 });
}
function init(){
 if(loaded)return;const app=$("#app");if(!app||app.classList.contains("hidden"))return;
 bind();load();
}
function start(){
 const app=$("#app");if(!app)return;
 const observer=new MutationObserver(init);observer.observe(app,{attributes:true,attributeFilter:["class"]});
 if(!app.classList.contains("hidden"))init();
}
if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",start,{once:true});else start();
})();
/* CHRISTMAS SALE ADD-ON: END */