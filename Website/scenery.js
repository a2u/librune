// One coordinate system for the full scene and the small theme swatches.
// Ridges, stars and windows are seeded, so switching back never moves them.
export const nuitSky = new Image();
nuitSky.src = new URL('./assets/nuit-sky.webp', import.meta.url);

function paintNuit(c, box, mini, footer){
  const {width:w, height:h} = box;
  const night='#070e21';
  c.fillStyle=night;
  c.fillRect(0,0,w,h);
  if(!nuitSky.naturalWidth)return;
  const {naturalWidth:sw,naturalHeight:sh}=nuitSky;
  if(mini){
    const crop=sh*w/h;
    c.drawImage(nuitSky,sw-crop,0,crop,sh,0,0,w,h);
    return;
  }
  const compact=w<=790;
  const top=footer ? 0 : compact ? 43 : 35;
  let height=compact ? Math.min(w/3,140) : Math.min(w/3,footer?h:520);
  if(!compact){
    // Leave room for both translated headlines and keep the figure in proportion.
    const title=document.querySelector(footer ? '.closing h2' : '.hero h1');
    const range=document.createRange();
    range.selectNodeContents(title);
    const margin=w-range.getBoundingClientRect().right+box.left;
    height=Math.min(height,Math.max(185,(margin-12)/.61));
  }
  // Scale only the empty central sky on wide displays.
  const edge=height*.93, crop=sh*.93;
  c.drawImage(nuitSky,0,0,crop,sh,0,top,edge,height);
  c.drawImage(nuitSky,crop,0,sw-2*crop,sh,edge,top,w-2*edge,height);
  c.drawImage(nuitSky,sw-crop,0,crop,sh,w-edge,top,edge,height);
  const fade=c.createLinearGradient(0,top,0,top+height);
  fade.addColorStop(0,night);
  fade.addColorStop(.19,night+'00');
  fade.addColorStop(compact ? .59 : .74,night+'00');
  fade.addColorStop(1,night);
  c.fillStyle=fade;
  c.fillRect(0,0,w,h);
  const shade=c.createLinearGradient(0,0,w,0);
  for(const [at,color] of [[.18,'00'],[.29,'30'],[.5,'70'],[.71,'30'],[.82,'00']]){
    shade.addColorStop(at,night+color);
  }
  c.fillStyle=shade;
  c.fillRect(0,0,w,h);
}

const worlds = {
  orbit: ['#030817','#0e193c','#233f78','#56669c','#aac7ee','#0c1937','#070d1d'],
  ink: ['#f7f0e2','#f8f2e7','#f9f2e2','#f2dfbe','#fff7eb','#333233','#f8f7f4'],
  harvest: ['#fbb46c','#ffd395','#ffe4aa','#ffbf67','#fff3bf','#723238','#fff3db'],
  arcade: ['#130f29','#331c54','#942c6d','#f86678','#ffd990','#381348','#1d102f'],
  tide: ['#aed5dc','#f3ecd9','#fff1d2','#ffd7a3','#fe8f54','#145475','#e9f3f5'],
  pines: ['#05171f','#0d3338','#246363','#7fa88a','#ffedb9','#0d3a35','#0d211d']
};

export function scene(canvas, theme, mode = 'hero') {
  const box = canvas.getBoundingClientRect();
  if (!box.width || !box.height) return;
  const mini = mode === 'swatch', footer = mode === 'end';
  const narrow = !mini && box.width < 700;
  const H = 920, W = H * box.width / box.height;
  const dpr = mini ? 2 : Math.min(devicePixelRatio, 2, 3200 / box.width);
  canvas.width = Math.round(box.width * dpr);
  canvas.height = Math.round(box.height * dpr);
  const c = canvas.getContext('2d', {alpha:false});
  if(theme==='nuit'){
    c.scale(canvas.width/box.width,canvas.height/box.height);
    return paintNuit(c,box,mini,footer);
  }
  c.scale(canvas.width/W, canvas.height/H);
  const pi = Math.PI, tau = 2*pi;
  let seed = 894;
  function random() {
    seed = (1664525 * seed + 1013904223) >>> 0;
    return seed / 4294967296;
  }
  const between = (lo, hi) => lo + (hi-lo)*random();
  const fill = col => c.fillStyle = col;
  function square(x,y,w,h,col){fill(col);c.fillRect(x,y,w,h)}
  function oval(x,y,rx,ry,col,rotation=0){
    c.beginPath();c.ellipse(x,y,rx,ry,rotation,0,tau);fill(col);c.fill();
  }
  function line(points,col,width=1,closed=false){
    c.beginPath();
    for(let i=0;i<points.length;i+=2) c.lineTo(points[i],points[i+1]);
    if(closed){c.closePath();fill(col);c.fill()}
    else {c.strokeStyle=col;c.lineWidth=width;c.stroke()}
  }
  const poly = (p,color) => line(p,color,0,true);
  function stops(grad,list){for(const [t,col] of list) grad.addColorStop(t,col);return grad}
  const gradient = (a,b,list)=>stops(c.createLinearGradient(0,a,0,b),list);
  function glow(x,y,r,col){
    const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,col);g.addColorStop(1,col.slice(0,7)+'00');
    square(x-r,y-r,r*2,r*2,g);
  }
  const [top,mid,sky,horizon,sun,low,base] = worlds[theme];
  const light = ['harvest','ink','tide'].includes(theme);
  const x = W*(mini ? .62 : narrow ? .87 : .836);
  const y = mini ? 413 : footer ? 482 : narrow ? 513 : 412;
  const scale=mini ? 1.8 : Math.min(1.2,W/1350);
  const r=mini ? 171 : narrow ? 52 : Math.min(105, W*.056);
  const forest = theme==='pines';
  square(0,0,W,H,gradient(0,H,[[0,top],[.255,mid],[.45,sky],[.565,horizon],[.64,low],[1,base]]));
  if(!light) {
    glow(x,y,W*.44,theme==='pines'?'#86daba66':theme==='orbit'?'#4381eb42':'#fa718a65');
    glow(W*.05,390,Math.min(W,575),'#80add122');
    if(!mini) {
      for(let i=0;i<W*.39;i++){
        const sx=between(0,W), sy=between(0,480);
        c.globalAlpha=between(.12,.78)*(sy>335?.5:1);
        const size=between(.22,1.33);
        oval(sx,sy,size,size,'#fffada');
        if (i%24===0){
          glow(sx,sy,12,'#fffab846');
          const a=between(3,7);
          poly([sx-a,sy,sx-.68,sy-.68,sx,sy-a*1.38,sx+.68,sy-.68,sx+a,sy,sx+.68,sy+.68,sx,sy+a*1.38,sx-.68,sy+.68],'#fff4cf');
        }
      }
      c.globalAlpha=1;
      if(!forest){
        for(const [u,v,len] of [[.155,193,118],[.786,127,49],[.932,264,75]]){
          const streak=stops(c.createLinearGradient(u*W,v,u*W+len,v-47),[[0,'#ffecdbd0'],[1,'#ffecdb00']]);
          poly([u*W,v-.7,u*W+len,v-47,u*W,v+.7],streak);glow(u*W,v,4,'#ffffdab0');
        }
      }
    }
  }
  function birds(bx,by,count,col){
    for(let i=0;i<count;i++){
      const a=between(3,11)*scale;
      const xx=bx+between(-85,85)*scale, yy=by+between(-36,36)*scale;
      c.beginPath();c.moveTo(xx-a,yy-a*.42);c.quadraticCurveTo(xx-a*.5,yy-a*.4,xx,yy);
      c.quadraticCurveTo(xx+a*.32,yy-a*.62,xx+a,yy-a*.64);
      c.quadraticCurveTo(xx+a*.41,yy-a*.4,xx,yy+a*.26);c.fillStyle=col;c.fill();
    }
  }
  function clouds(amount,color){
    for(let i=0;i<amount;i++){
      const u=random()*W, v=between(310,518);
      const len=between(40,290), height=between(1,9);
      c.globalAlpha=between(.045,.22);
      const pts=[u-len/2,v];
      for(let j=0;j<=30;j++){
        const f=j/30;
        pts.push(u+len*(f-.5),v-Math.sin(pi*f)*height*(1+.35*Math.sin(13*f)+random()*.2));
      }
      pts.push(u+len*.6,v+1,u+len*.12,v+height*.31);
      poly(pts,color);
    }
    c.globalAlpha=1;
  }
  function orb(col){
    if(forest || theme==='harvest'){
      glow(x,y,r*3.2,'#ffb35272');glow(x,y,r*1.5,'#ffb06299');
      for(const size of [1.32,1.67,2.1]) {
        c.beginPath();c.arc(x,y,r*size,0,tau);
        c.strokeStyle='#ffefd841';c.lineWidth=.85;c.stroke();
      }
    }
    oval(x,y,r,r,col);
  }
  function pine(u,v,h,col) {
    const w=h*between(.113,.195);
    square(u-h*.012,v-h*.89,h*.024,h*.91,col);
    const sides=[];
    for(const dir of [-1,1]){
      const pts=[];
      for(let j=0;j<13;j++){
        const t=(j+1)/13, a=between(.69,1.3)*dir*w*Math.pow(t,.68);
        pts.push(u+a*.36,v-h+t*h*.69,u+a*.78,v-h+t*h*.79,u+a,v-h+t*h*.87);
      }
      sides.push(pts);
    }
    const p=[u,v-h,...sides[0]];
    for(let i=sides[1].length-2;i>=0;i-=2)p.push(sides[1][i],sides[1][i+1]);
    poly(p,col);
  }
  // An uneven, continuous skyline with progressively sharper near layers.
  function ridge(f,col,rough=1,trees=0) {
    const points=[-2,H],edge=[];
    for(let i=-2;i<W+5;i+=2){
      const a=f(i/W)+rough*(Math.sin(i*.036)+.44*Math.sin(i*.078)+.29*Math.sin(i*.153)+.2*random());
      edge.push([i,a]);points.push(i,a);
    }
    poly([...points,W+3,H],col);
    if(trees){
      for(let i=0;i<edge.length;i+=Math.max(1,Math.floor(trees*between(.024,.077)))){
        const [u,v]=edge[i];pine(u,v+5,between(.23,1)*trees,col);
      }
    }
  }
  const bowl=t=>Math.pow(Math.abs(2*t-1),2);
  function alpine(){
    orb(gradient(y-r,y+r,[[0,'#fff5ce'],[1,'#ffdf99']]));
    clouds(mini?10:43,'#ffddac');
    const palette=['#4d8672','#326961','#215150','#153e3d','#0b302e','#07211f','#061a1b'];
    const offset=narrow?70:0;
    ridge(t=>505+offset+37*Math.sin(t*13-1.6)+15*Math.sin(t*39)-55*bowl(t),palette[0],4);
    ridge(t=>526+offset+31*Math.cos(t*14-3)+22*Math.sin(t*27)-77*bowl(t),palette[1],3);
    ridge(t=>552+offset-102*bowl(t)+26*Math.cos(t*17)+9*Math.sin(t*41),palette[2],2,18);
    ridge(t=>570+offset-67*bowl(t)+26*Math.cos(t*13+1),palette[3],2,33);
    // Warm band of reflected sky.
    square(0,562+offset,W,300,gradient(562+offset,752,[[0,'#5e8e75'],[1,palette[4]]]));
    for(let i=0;i<550;i++){
      const a=between(562,711)+offset;
      square(between(0,W),a,between(4,58),between(.5,1.9),i%2?'#fff4d82a':'#35234930');
      if(i<110)square(x+between(-1,1)*r*.9,a,between(1,46),1,'#ffde9069');
    }
    ridge(t=>664+offset-170*bowl(t)+46*Math.sin(t*12-1.3),palette[4],2,47);
    ridge(t=>751+offset-239*bowl(t)-72*Math.sin(t*9+.1),palette[5],1,67);
    if(!mini && !narrow){
      const bx=W*.116,by=499;
      ridge(t=>by+10+1200*Math.pow(t-.1,2)+Math.max(t-.116,0)*520,palette[6],1);
      // A tiny lamp-lit cabin in the left treeline.
      const k=Math.min(1,W/1360);
      c.save();c.translate(bx,by);c.scale(k,k);
      poly([-59,-5,44,-4,88,45,-59,28],palette[6]);
      square(-26,-52,7,28,'#231834');
      poly([-44,0,-44,-24,-4,-27,15,-52,39,-24,39,0],palette[6]);
      poly([-54,-23,-32,-53,15,-53,-5,-23],'#45283f');
      line([-53,-23,-32,-53,15,-53,43,-21],'#eb9679',1.8);
      poly([-10,-19,15,-56,45,-20,38,-22,15,-48,-2,-19],'#160f24');
      for(const wx of [-35,-21,6,16]){
        square(wx,-18,6,11,'#ffbd67');glow(wx+3,-12,16,'#ff8b3166');
        square(wx,-14,6,1,'#8b4e43')
      }
      oval(15,-32,3,3,'#ffca73');glow(15,-32,11,'#ff883c66');
      c.restore();
      for(let i=0;i<8;i++){const u=bx-72-i*22;pine(u,by+12,between(68,167),palette[6])}
      pine(bx+54,by+22,92,palette[6]);pine(bx+72,by+35,74,palette[6]);
    }
    ridge(t=>870-314*bowl(t)+36*Math.sin(22*t),'#071e1c',1,96);
    for(let i=0;i<24;i++){
      const u=between(-.013,.09);
      pine(W*(i%2?u:1-u),between(685,830),between(136,370)*(1-u*5),'#071e1c');
    }
  }

  function space(){
    const a=mini?138:narrow?39:Math.min(116,W*.073), b=narrow?y-24:y-95;
    glow(x,b,a*1.8,'#9283f77e');
    function rings(start){
      c.save();c.translate(x,b);c.rotate(-.30);c.scale(1,.17);
      for(const [radius,thickness,color] of [[1.31,.1,'#ae83c345'],[1.49,.18,'#ffbf90ad'],[1.67,.11,'#ffdeb1'],[1.78,.023,'#ffdaaa'],[1.88,.08,'#f3bf97be'],[2,.012,'#ffdeac']]){
        c.beginPath();c.arc(0,0,a*radius,start,start+pi);c.strokeStyle=color;c.lineWidth=a*thickness;c.stroke();
      }
      c.restore();
    }
    rings(pi);
    c.save();c.beginPath();c.arc(x,b,a,0,tau);c.clip();c.translate(x,b);c.rotate(-.30);
    square(-a,-a,a*2,a*2,gradient(-a,a,[[0,'#ffc091'],[.36,'#cf687d'],[.6,'#653773'],[1,'#131033']]));
    for(let i=0;i<60;i++)oval(0,between(-a,a),a*1.3,between(.5,6),i%2?'#ffdbac19':'#2e23531b');
    glow(a*.62,-a*.74,1.1*a,'#fff2bbde');glow(-a*.68,a*.24,1.67*a,'#050c2dfa');
    c.restore();rings(0);
    oval(x-a*1.43,b-a*.99,a*.16,a*.16,'#7fdaff');
    oval(x-a*1.48,b-a*.97,a*.15,a*.15,'#2c5384');
    if(!mini)for(let i=0;i<3;i++) {
      c.beginPath();c.ellipse(W*.52,630,W*(.58+i*.04),220+i*42,-.19,0,tau);
      c.strokeStyle='#a1ccfd24';c.lineWidth=1;c.stroke();
    }
    ridge(t=>535+50*Math.cos(8*t)-110*bowl(t),'#283865',3);
    ridge(t=>582+38*Math.sin(t*22)-100*bowl(t),'#17264c',5);
    ridge(t=>686+60*Math.sin(t*8)-172*bowl(t),'#0a142e',2);
  }
  function arcade(){
    const px=mini?13:5;
    glow(x,y,r*2,'#ff926b88');
    for(let i=-r;i<r;i+=px) {
      const w=Math.round(Math.sqrt(r*r-i*i)/px)*px;
      if (i<0||Math.floor(i/px)%3) square(x-w,y+i,w*2,px+.2,i<0?'#ffe4a0':'#ffb574');
    }
    for(let j=0;j<4;j++) {
      const col=['#772951','#4b204c','#321736','#190f24'][j];
      for(let i=-5;i<W;) {
        const w=Math.round(between(3,10))*px,h=px*Math.round((505+75*j+Math.sin(i*.018+j)*35-70*bowl(i/W)-between(0,76))/px);
        square(i,h,w,H-h,col);
        if(random()<.5)square(i+px,h-px*2,w*.56,px*2,col);
        if(random()<.25)square(i+px,h-px*6,px*.52,px*6,col);
        if(!mini)for(let row=0;row<25;row+=2)for(let k=1;k+1<w/px;k+=2)
          if(random()<.33)square(i+k*px,h+(row+1)*px,px,px,random()<.3?'#ffc078':'#fc798d66');
        i+=w-1;
      }
    }
  }
  function woodcut(){
    const ink=theme==='ink';
    if(ink)for(let j=0;j<256;j++){
      const t=j*tau/256;
      if(Math.sin(t)<-.28 && Math.cos(t)<0) continue;
      line([x,y,x+W*Math.cos(t),y+W*Math.sin(t)],'#371a131c',between(.5,1.8));
    }
    orb(ink?'#df3926':'#ed744d');birds(x-r*.45,y-r*.42,7,ink?'#291818':'#3e5b61');
    const colors=ink?['#a48e7d','#6d6053','#302f2b','#19191c']:['#7fa59e','#407a8b','#175573','#103c59'];
    const peak=narrow?W*.1:W*.14;
    const edge=t=>Math.min(580,369+Math.abs(t*W-peak)*.74+7*Math.sin(t*22));
    ridge(edge,colors[0],1.6);
    poly([peak-80,436,peak,369,peak+98,444,peak+25,407,peak+31,423,peak-7,400,peak-26,428,peak-27,411],'#fff9e9');
    for(let i=0;i<3;i++){
      const f=t=>501+74*i+42*Math.sin(t*14+i*1.79)-50*bowl(t);
      ridge(f,colors[i+1],ink?2:0,ink?i*18:0);
      if(!ink)for(let k=0;k<8;k++){
        const pts=[];
        for(let u=0;u<=W+4;u+=4)pts.push(u,f(u/W)+k*6);
        line(pts,k===0?'#fff8dc':'#ffe6b742',k===0?3:1.1);
      }
    }
    if(ink)for(let i=0;i<W;i+=16){
      const b=520+44*Math.cos(i*.014)+between(-8,24);
      square(i,b,17,H-b,'#1d1b1b');poly([i-3,b,i+7,b-9,i+21,b],'#1d1b1b');
      if(random()<.6)square(i+6,b+8,4,8,'#fff2c6');
    }
  }
  function amber(){
    orb('#fff9d6');clouds(28,'#fffbd4');birds(W*.13,358,5,'#824426');
    const colors=['#ec9341','#c76930','#96412a','#5a2a27','#3f2124'];
    for(let j=0;j<5;j++){
      const f=t=>473+j*55+48*Math.cos(t*10+j*1.8)-40*bowl(t);
      ridge(f,colors[j],.18);
      if(j===1)for(let i=0;i<7;i++){
        const u=.04+i*.019,v=f(u),h=between(28,94);
        square(u*W,v-h*.4,3,h*.47,'#653224');
        oval(u*W,v-h*.58,h*.085,h*.52,'#783326');
      }
    }
  }
  if(forest)alpine();
  else if(theme==='orbit')space();
  else if(theme==='arcade')arcade();
  else if(theme==='harvest')amber();
  else woodcut();

  if(mini)return;
  // Protect the central type without dimming the illustration at the edges.
  c.save();c.translate(W*.5,footer?386:334);c.scale(Math.max(W*.33,330),footer?430:narrow?245:295);
  const veil=c.createRadialGradient(0,0,0,0,0,1.11);
  const shade=light?(theme==='harvest'?'#ffda91':'#fff1da'):forest?'#082a29':'#150f32';
  stops(veil,[[0,shade+'c2'],[.56,shade+'67'],[.93,shade+'00'],[1,shade+'00']]);
  square(-2,-2,4,4,veil);c.restore();
  square(0,0,W,H,gradient(0,H,[[0,base+'00'],[.66,base+'00'],[1,base]]));
}
