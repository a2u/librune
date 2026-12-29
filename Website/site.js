import {scene,nuitSky} from './scenery.js';

const $ = selector => document.querySelector(selector);
const all = selector => document.querySelectorAll(selector);
const root = document.documentElement;
const themes = ['pines','orbit','ink','harvest','arcade','tide','nuit'];
const screens = ['library','details','kindle','notes'];
const content = {
  ru: {
    title:'Librune — библиотека для Mac и Kindle',
    first:'Все книги на Mac.', second:'В один клик на Kindle.',
    lead:'Читайте, собирайте цитаты и отправляйте книги по USB. Librune сам превратит EPUB в KFX или AZW3.',
    pinesCredits:'Для темы «Сосны» мы собрали 12 классических детективов и нарисовали обложки в стиле старых афиш. Сами книги в приложение не входят.',
    orbitCredits:'Для темы «Орбита» мы выбрали 12 книг о космосе и нарисовали обложки в стиле ретрофутуристических плакатов. Сами книги в приложение не входят.',
    inkCredits:'Для «Чернил» мы выбрали 12 книг японских писателей. На каждой обложке есть деталь из книги. Сами книги в приложение не входят.',
    harvestCredits:'В «Урожае» собраны книги из Турции, Ирана, арабского мира и Африки. Для каждой мы нарисовали обложку в виде арочного окна. Сами книги в приложение не входят.',
    arcadeCredits:'Для «Аркады» мы нарисовали пиксельные обложки к 12 книгам об играх и игровых мирах. Сами книги в приложение не входят.',
    tideCredits:'В «Приливе» мы собрали 12 научно-популярных книг и проиллюстрировали их обложки с помощью простых геометрических фигур. Сами книги в приложение не входят.',
    nuitCredits:'Для темы «Небо Нуит» мы создали серию демонстрационных обложек. Это список книг на скриншотах. Сами книги в приложение не входят.',
    covers:'Обложки книг',
    get:'Исходники на GitHub', playSlides:'Запустить показ слайдов', up:'Наверх',
    features:'Возможности',themes:'Оформление',faq:'Вопросы', faqTitle:'Частые вопросы',
    featureTitle:'От первой страницы до последней заметки.',end:'Что почитаем сегодня?',
    labels:['Сосны','Орбита','Чернила','Урожай','Аркада','Прилив','Небо Нуит'],
    gallery:['Библиотека','Карточка книги','Kindle','Блокнот'],
    hints:['Перетащите папку с книгами в Librune или добавьте её для автоматического импорта.',
      'Откройте карточку книги, чтобы изменить обложку, автора или название.',
      'Выберите KFX или AZW3. Отправьте книгу сразу или оставьте в очереди до подключения Kindle.',
      'Выделяйте цитаты цветом, добавляйте заметки и экспортируйте их в Markdown.'],
    parts:[
      ['Свои полки','Выберите папку, и новые книги сами появятся в библиотеке. Найдите нужную по автору, серии или фразе из текста. В карточке можно поправить название и заменить обложку.'],
      ['Отправка на Kindle','Подключите Kindle по USB. Librune подготовит EPUB в выбранном формате и покажет, какие книги уже на устройстве. Если Kindle остался дома, добавьте книгу в очередь.'],
      ['Цитаты и заметки','Выделяйте отрывки в читалке и собирайте их в блокноте. Сюда же можно импортировать заметки из My Clippings.txt на Kindle, а затем сохранить подборку в Markdown.']
    ],
    questions:[
      ['Что нужно для запуска Librune?', 'Текущая сборка рассчитана на Mac с чипом Apple и macOS 14 или новее. Для подключения Kindle по MTP понадобятся библиотеки libmtp и libusb.'],
      ['Какие форматы поддерживаются?', 'В библиотеку можно добавить EPUB, PDF, AZW, AZW3, MOBI, KFX и TXT. Для EPUB и PDF есть встроенная читалка. Для других форматов доступно текстовое представление.'],
      ['Нужен ли Calibre для отправки на Kindle?', 'Нет. Встроенный конвертер boko обрабатывает EPUB без DRM прямо на Mac. Для новых библиотек выбран KFX. При желании можно переключиться на AZW3. Оригинал остаётся в библиотеке.'],
      ['Можно ли пользоваться без интернета?', 'Да. Чтение, заметки, конвертация и отправка по USB работают локально. Интернет нужен для онлайн-каталогов и поиска сведений о книгах.'],
      ['Как сменить тему в приложении?', 'Нажмите на палитру в верхней панели или используйте ⇧⌘Y. Выберите один из семи пейзажей. Оформление сайта и приложения сохраняется отдельно.']
    ],
    pause:'Остановить', play:'Показать все темы', close:'Закрыть', prev:'Предыдущий экран',next:'Следующий экран', menu:'Меню', lang:'Switch to English',
    fit:'Показать весь экран',preview:'Увеличить экран'
  },
  en: {
    title:'Librune — a library for Mac and Kindle',
    first:'Your books on Mac.', second:'One click to Kindle.',
    lead:'Read, collect quotes and send books over USB. Librune converts EPUB to KFX or AZW3 on your Mac.',
    pinesCredits:'The Pines collection pairs 12 classic mysteries with original covers inspired by vintage posters. The books shown here are not included with Librune.',
    orbitCredits:'The Orbit collection pairs 12 science fiction novels with original covers inspired by retro space posters. The books shown here are not included with Librune.',
    inkCredits:'Ink features 12 works of Japanese fiction. Each original cover picks out a detail from the story. The books shown here are not included with Librune.',
    harvestCredits:'Harvest brings together writing from Turkey, Iran, the Arab world and Africa. Each original cover frames a scene in an arched window. The books shown here are not included with Librune.',
    arcadeCredits:'Arcade pairs 12 books about gaming and imaginary worlds with original pixel art. The books shown here are not included with Librune.',
    tideCredits:'Tide explores science through 12 books with original covers inspired by scientific diagrams. The books shown here are not included with Librune.',
    nuitCredits:'The Nuit’s Sky collection features original cover designs created for this demo. The books shown here are not included with Librune.',
    covers:'Book covers',
    get:'Source on GitHub',playSlides:'Play slideshow',up:'Back to top',
    features:'Features',themes:'Themes',faq:'FAQ',faqTitle:'Common questions',
    featureTitle:'From the first page to the last note.',end:'What will you read today?',
    labels:['Pines','Orbit','Ink','Harvest','Arcade','Tide','Nuit’s Sky'],
    gallery:['Library','Book details','Kindle','Notebook'],
    hints:['Drop a folder of books into Librune or watch it to import new titles automatically.',
      'Open a book’s details to change the cover, title or author.',
      'Choose KFX or AZW3. Send a book now or queue it until your Kindle connects.',
      'Highlight your favorite lines, add notes and export them as Markdown.'],
    parts:[
      ['A shelf of your own','Watch a folder to add new books automatically. Find a book by author, series or a phrase from the text. Edit the title and swap the cover in the details panel.'],
      ['Send to Kindle','Connect over USB. Librune converts EPUB to your chosen format and shows what’s on the device. Left your Kindle at home? Queue the book for later.'],
      ['Highlights and notes','Collect passages from the reader in your notebook. Import highlights from My Clippings.txt on your Kindle, then export your selection to Markdown.']
    ],
    questions:[
      ['What do I need to run Librune?', 'The current build runs on Apple silicon Macs with macOS 14 or later. Kindle devices using MTP require the libmtp and libusb libraries.'],
      ['Which formats can I import?', 'Add EPUB, PDF, AZW, AZW3, MOBI, KFX and TXT files to your library. The reader displays EPUB and PDF directly and offers a text view for other formats.'],
      ['Do I need Calibre to send books?', 'No. The built-in boko converter processes DRM-free EPUB files on your Mac. New libraries default to KFX. Switch to AZW3 at any time. Your original stays in the library.'],
      ['Can I use Librune offline?', 'Yes. Reading, notes, conversion and USB transfers all work offline. You only need the internet to browse online catalogs and look up book details.'],
      ['How do I change the theme in the app?', 'Click the palette at the top or press ⇧⌘Y. Choose one of seven landscapes. The app and this site remember their own themes independently.']
    ],
    pause:'Pause', play:'Cycle themes', close:'Close',prev:'Previous screen',next:'Next screen',menu:'Menu',lang:'Переключить на русский',
    fit:'Fit to screen',preview:'Enlarge preview'
  }
};

const read = key => {try{return localStorage.getItem('librune-'+key) ?? localStorage.getItem('listral-'+key)}catch{return null}};
const save = (key,value) => {try{localStorage.setItem('librune-'+key,value)}catch{}};
let lang = read('lang')==='ru'?'ru':'en';
const query = new URLSearchParams(location.search);
const requested = query.get('theme');
let theme = [requested,read('theme')].find(value=>themes.includes(value)) ?? 'pines';
const reducedMotion=matchMedia('(prefers-reduced-motion: reduce)');
const themeInterval=8000;
let selected = 0, slide = 0, playing = !reducedMotion.matches && query.get('autoplay')!=='0', timer;
const copy = () => content[lang];
const asset = (key,style=theme) => 'assets/'+lang+'/'+style+(key==='library'?'':'-'+key)+'.webp';
const demo = $('#demo');
const credits = $('#credits');
$('#show-credits').onclick=()=>credits.showModal();
credits.onclick=e=>{if(e.target===credits)credits.close()};
const arrow = '<svg aria-hidden="true"><use href="#icon-next"/></svg>';

for(let i=0;i<54;i++){
  const dot = document.createElement('i');
  dot.style.cssText='left:'+Math.random()*100+'%;top:'+Math.random()*74+'%;--d:'+(2+Math.random()*5)+'s;--delay:-'+Math.random()*7+'s';
  $('.dust').append(dot);
}
themes.forEach((name,i)=>{
  const button = document.createElement('button');
  button.className = 'swatch';
  button.innerHTML = '<canvas aria-hidden="true"></canvas><svg aria-hidden="true"><use href="#check"/></svg>';
  button.onclick = ()=>{
    button.focus({preventScroll:true});
    select(i);
  };
  $('#options').append(button);
});
const swatches=[...all('.swatch')];
function select(index){
  playback(false);
  theme=themes[(index+themes.length)%themes.length];
  save('theme',theme);
  changeTheme();
}
$('#options').onkeydown=event=>{
  if(!['ArrowLeft','ArrowRight','Home','End'].includes(event.key))return;
  event.preventDefault();
  const index=event.key==='Home'?0:event.key==='End'?themes.length-1:themes.indexOf(theme)+(event.key==='ArrowRight'?1:-1);
  select(index);
  swatches[themes.indexOf(theme)].focus({preventScroll:true});
};
function playback(start){
  clearInterval(timer);
  playing=start;
  $('#autoplay').setAttribute('aria-pressed',String(start));
  $('#autoplay').setAttribute('aria-label',start?copy().pause:copy().play);
  if(start)timer=setInterval(()=>{
    if(document.hidden || credits.open)return;
    theme=themes[(themes.indexOf(theme)+1)%themes.length];
    changeTheme();
  },themeInterval);
}
$('#autoplay').onclick=()=>{
  if(playing)save('theme',theme);
  playback(!playing);
};
// Snapshots let the same wave reveal the artwork, type and Mac window together.
let transition, revision=0;

function waveOrigin(button){
  const bounds=button.getBoundingClientRect();
  const x=bounds.left+bounds.width/2;
  const y=Math.max(0,Math.min(innerHeight,bounds.top+bounds.height/2));
  const reach=Math.hypot(Math.max(x,innerWidth-x),Math.max(y,innerHeight-y));

  // A pair of phase-shifted swells makes a soft, irregular edge. Both
  // flatten at the end so that even the most distant corner is covered.
  for(let frame=0;frame<=8;frame++){
    const t=frame/8;
    const spread=1-(1-t)**2.1;
    const swell=Math.sin(Math.PI*t)*Math.min(42,reach*.058);
    const points=Array.from({length:112},(_,i)=>{
      const a=i*2*Math.PI/112;
      const r=(reach+3)*spread+swell*(Math.sin(5*a-4*t)+.45*Math.sin(8*a+5*t));
      return (x+r*Math.cos(a)).toFixed(1)+'px '+(y+r*Math.sin(a)).toFixed(1)+'px';
    });
    root.style.setProperty('--wave-'+frame,'polygon('+points.join(',')+')');
  }
}

function cancelWave(){
  revision++;
  transition?.skipTransition();
  transition=null;
}

async function changeTheme(){
  cancelWave();
  const request=revision;
  if(theme===root.dataset.theme)return;
  if(!document.startViewTransition || reducedMotion.matches || document.hidden){
    renderTheme();
    return;
  }
  // Keep the old scene visible while an uncached screenshot loads.
  const pending=['library'];
  const frame=$('#feature-shot').getBoundingClientRect();
  if(frame.top<innerHeight && frame.bottom>0)pending.push(screens[selected+1]);
  await Promise.allSettled(pending.map(key=>{
    const next=new Image();
    next.src=asset(key);
    return next.decode();
  }));
  if(request!==revision)return;
  waveOrigin(swatches[themes.indexOf(theme)]);
  const wave=document.startViewTransition(()=>{
    if(request===revision)renderTheme();
  });
  transition=wave;
  wave.ready.catch(()=>{}); // A later click can skip the snapshot.
  wave.finished.then(()=>{if(transition===wave)transition=null});
}

function draw(){
  scene($('#art'),theme);
  scene($('#closing-art'),theme,'end');
}
function renderTheme(){
  root.dataset.theme=theme;
  credits.querySelectorAll('[data-collection]').forEach(list=>list.hidden=list.dataset.collection!==theme);
  $('meta[name=theme-color]').content=getComputedStyle(root).getPropertyValue('--bg');
  swatches.forEach((button,i)=>button.setAttribute('aria-pressed',String(themes[i]===theme)));
  $('#shot').src=asset('library');
  $('#shot').alt='Librune · '+copy().gallery[0]+' · '+copy().labels[themes.indexOf(theme)];
  feature(selected);
  draw();
}
let resizing;
function layout(){
  clearTimeout(resizing);
  resizing=setTimeout(()=>{
    swatches.forEach((button,i)=>scene(button.firstElementChild,themes[i],'swatch'));
    draw();
  },80);
}
window.addEventListener('resize',layout);
nuitSky.addEventListener('load',layout);
let featureOpen=true;
function feature(index){
  selected=index;
  all('.feature').forEach((item,i)=>{
    const expanded=featureOpen && i===index;
    item.firstElementChild.setAttribute('aria-expanded',String(expanded));
    item.lastElementChild.inert=!expanded;
  });
  $('#feature-shot').src=asset(screens[index+1],root.dataset.theme);
  $('#feature-shot').alt=copy().gallery[index+1];
}
function translate(){
  cancelWave();
  const t=copy();
  root.lang=lang;
  document.title=t.title;
  $('meta[name=description]').content=t.lead;
  all('[data-t]').forEach(el=>el.textContent=t[el.dataset.t]);
  $('#language span').textContent=lang.toUpperCase();
  for(const [el,label] of [['#language',t.lang],['#options',t.themes],['#hamburger-btn',t.menu],['#credits button',t.close],['#dismiss',t.close],['#fit',t.fit],['#prev',t.prev],['#next',t.next]]){
    $(el).setAttribute('aria-label',label);
  }
  all('.app-window').forEach(el=>el.title=t.preview);
  t.labels.forEach((label,i)=>swatches[i].setAttribute('aria-label',label));
  $('#feature-list').replaceChildren(...t.parts.map(([label,desc],i)=>{
    const part=document.createElement('div');
    part.className='feature';
    part.innerHTML='<button aria-controls="part-'+i+'"><span></span>'+arrow+'</button><div class="description" id="part-'+i+'"><div><p></p></div></div>';
    part.querySelector('span').textContent=label;
    part.querySelector('p').textContent=desc;
    part.firstElementChild.onclick=()=>{
      featureOpen=i!==selected || !featureOpen;
      feature(i);
    };
    return part;
  }));
  $('#questions').replaceChildren(...t.questions.map(([title,text])=>{
    const item=document.createElement('details');
    item.innerHTML='<summary></summary><div><p></p></div>';
    item.firstElementChild.textContent=title;
    item.querySelector('p').textContent=text;
    return item;
  }));
  playback(playing);
  renderTheme();
}
$('#language').onclick=()=>{
  lang=lang==='ru'?'en':'ru';
  save('lang',lang);translate();
};
let demoTimer;
function runDemo(run){
  const progress=$('.demo-progress');
  clearTimeout(demoTimer);
  demoTimer=null;
  progress.classList.remove('run');
  $('#demo-toggle').setAttribute('aria-pressed',String(run));
  $('#demo-toggle').setAttribute('aria-label',run?copy().pause:copy().playSlides);
  if(!run)return;
  void progress.offsetWidth;
  progress.classList.add('run');
  demoTimer=setTimeout(()=>{
    if(slide===screens.length-1)return runDemo(false);
    showSlide(slide+1,true);
  },6000);
}
// The localized screenshots share a 1250 × 814 layout. Center the inspector
// on small screens where the desktop window is wider than the dialog.
function positionShot(){
  if(!demo.open)return;
  const frame=$('.viewer-shot');
  const focus=[0, .85, .17, .22][slide];
  frame.scrollTo(frame.scrollWidth*focus-frame.clientWidth/2,0);
}
$('#fit').onclick=()=>{
  const fit=$('.viewer-shot').classList.toggle('fit');
  $('#fit').setAttribute('aria-pressed',String(fit));
  positionShot();
};
window.addEventListener('resize',positionShot);
function showSlide(index, autoplay=false){
  runDemo(autoplay);
  slide=(index+screens.length)%screens.length;
  $('#demo-title').textContent=(slide+1)+' / '+screens.length+'   ·   '+copy().gallery[slide];
  $('#demo-image').src=asset(screens[slide]);
  $('#demo-image').alt=copy().gallery[slide];
  requestAnimationFrame(positionShot);
  $('#step').textContent=copy().hints[slide];
}
all('[data-demo]').forEach(button=>button.onclick=()=>{
  playback(false);
  cancelWave();
  if(root.dataset.theme!==theme)renderTheme();
  showSlide(button.id==='feature-window'?selected+1:0);
  demo.showModal();
});
$('#demo-toggle').onclick=()=>{
  if (!demoTimer && slide===screens.length-1)showSlide(0,true);
  else runDemo(!demoTimer);
};
demo.onclose=()=>runDemo(false);
document.addEventListener('visibilitychange',()=>{if(document.hidden && demo.open)runDemo(false)});
$('#dismiss').onclick=()=>demo.close();
demo.onclick=e=>{if(e.target===demo)demo.close()};
$('#next').onclick=()=>showSlide(slide+1);
$('#prev').onclick=()=>showSlide(slide-1);
function menu(open){
  $('#nav').classList.toggle('open',open);
  $('#hamburger-btn').setAttribute('aria-expanded',String(open));
  $('#hamburger-btn use').setAttribute('href',open?'#close':'#hamburger');
}
$('#hamburger-btn').onclick=()=>menu(!$('#nav').classList.contains('open'));
document.addEventListener('click',e=>{if(!e.target.closest('#hamburger-btn'))menu(false)});
$('a[href="#themes"]').onclick=()=>{
  const active=swatches[themes.indexOf(theme)];
  active.focus({preventScroll:true});
};
document.addEventListener('keydown',e=>{
  if(e.key==='Escape'){menu(false);playback(false)}
  if(!demo.open)return;
  if(e.key==='ArrowRight')showSlide(slide+1);
  if(e.key==='ArrowLeft')showSlide(slide-1);
});
translate();
layout();
