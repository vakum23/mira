const E=(cx,cy,rx,ry)=>`M${cx-rx} ${cy} a${rx} ${ry} 0 1 0 ${2*rx} 0 a${rx} ${ry} 0 1 0 ${-2*rx} 0`;
const H=(cx,cy,s)=>`M${cx} ${cy+s*0.9} C${cx-s*1.7} ${cy-s*0.1} ${cx-s*0.8} ${cy-s*1.4} ${cx} ${cy-s*0.45} C${cx+s*0.8} ${cy-s*1.4} ${cx+s*1.7} ${cy-s*0.1} ${cx} ${cy+s*0.9}Z`;
const SP=(cx,cy,r)=>`M${cx} ${cy-r} Q${cx} ${cy} ${cx+r} ${cy} Q${cx} ${cy} ${cx} ${cy+r} Q${cx} ${cy} ${cx-r} ${cy} Q${cx} ${cy} ${cx} ${cy-r}Z`;
const DROP=(x,y,s)=>`M${x} ${y} c${4*s} ${6*s} ${7*s} ${10*s} ${7*s} ${13*s} a${7*s} ${7*s} 0 1 1 ${-14*s} 0 c0 ${-3*s} ${3*s} ${-7*s} ${7*s} ${-13*s}z`;
const dots=(y,rx,ry)=>E(46,y,rx,ry)+' '+E(74,y,rx,ry);
const cat=(y)=>E(47.8,y,1.9,1.9)+' '+E(75.8,y,1.9,1.9);
const happy='M39 62 Q46 52 53 62 M67 62 Q74 52 81 62';
const closed='M39 59 Q46 66 53 59 M67 59 Q74 66 81 59';
const blush=E(33,75,8,5)+' '+E(87,75,8,5);
const MOODS=[
{id:'joyful',label:'Joyful',top:'#FFF6D2',mid:'#FFD866',bot:'#EFA23A',ink:'#5A3A12',eS:happy,mF:'M42 72 Q60 99 78 72 Q60 78 42 72Z',bl:blush,blush:'#FF7B54',x:SP(100,20,10)+' '+SP(17,30,6),xFill:'#F5B32F'},
{id:'excited',label:'Excited',top:'#FFE8D6',mid:'#FFAE7A',bot:'#EA6A3A',ink:'#4A200C',eF:dots(58,6.5,8),c:E(48.5,54.5,2.6,2.6)+' '+E(76.5,54.5,2.6,2.6),mF:'M44 74 Q60 102 76 74 Q60 80 44 74Z',bl:blush,blush:'#D9402A',x:SP(101,18,11)+' '+SP(18,24,6)+' '+SP(108,44,5),xFill:'#FFC24A'},
{id:'loved',label:'Loved',top:'#FFE6EE',mid:'#FFA6C2',bot:'#E5568A',ink:'#5A1430',eF:H(46,59,7.5)+' '+H(74,59,7.5),ec:'#D7266A',mS:'M48 78 Q60 89 72 78',bl:blush,blush:'#FF5C8D',x:H(101,22,9)+' '+H(18,34,5),xFill:'#FF4F86'},
{id:'grateful',label:'Grateful',top:'#EDF8E2',mid:'#AEDB8F',bot:'#5E9E48',ink:'#24451A',eS:happy,mS:'M46 76 Q60 89 74 76',bl:blush,blush:'#E77A7A',x:H(100,24,8),xFill:'#F27C8E'},
{id:'proud',label:'Proud',top:'#FFF3DC',mid:'#FFD08E',bot:'#E2963A',ink:'#563210',eS:'M39 60 Q46 55 53 60 M67 60 Q74 55 81 60',mS:'M45 76 Q63 90 79 72',bl:blush,blush:'#F08A5D',x:'M41 14 l7 9 l12 -13 l12 13 l7 -9 l-3 16 h-32z',xFill:'#F5B83D'},
{id:'content',label:'Content',top:'#FFEEE2',mid:'#FFC9A4',bot:'#E58E5C',ink:'#57290F',eF:dots(60,5,6.5),c:cat(57.4),mS:'M45 76 Q60 88 75 76',bl:blush,blush:'#E86A4A'},
{id:'calm',label:'Calm',top:'#E2F8F3',mid:'#A2DED1',bot:'#4A9C8E',ink:'#1D4842',eS:closed,mS:'M48 78 Q60 85 72 78',xs:'M86 20 q5 -5 10 0 t10 0 M90 30 q4 -4 8 0 t8 0',xc:'#4A9C8E'},
{id:'hopeful',label:'Hopeful',top:'#E8F1FF',mid:'#AECBF8',bot:'#5C86D4',ink:'#1C3260',eF:dots(55,5,6.5),c:cat(51.6),mS:'M50 77 Q60 84 70 77',bl:blush,blush:'#8DA9EE',x:SP(100,20,11),xFill:'#FFD25E'},
{id:'focused',label:'Focused',top:'#EFEAFF',mid:'#C2B3F3',bot:'#7763C6',ink:'#2B1E5A',eS:'M37 50 L53 53 M83 50 L67 53',eF:dots(62,4.6,5),c:cat(60),mS:'M50 80 L70 80',xs:'M98 14 v14 M91 21 h14',xc:'#7763C6'},
{id:'tired',label:'Tired',top:'#F1EEF7',mid:'#CCC5DF',bot:'#8981A6',ink:'#393355',eS:'M38 61 h15 M67 61 h15',eF:'M39 61 a6.5 5 0 0 0 13 0Z M68 61 a6.5 5 0 0 0 13 0Z',mF:E(60,83,5,4),xs:'M86 30 h9 l-9 9 h9 M99 14 h7 l-7 7 h7',xc:'#6E6690'},
{id:'bored',label:'Meh',top:'#F5F1EC',mid:'#DAD1C5',bot:'#9C9283',ink:'#413A30',eS:'M38 58 h15 M67 58 h15',eF:'M39 58 a6.5 6 0 0 0 13 0Z M68 58 a6.5 6 0 0 0 13 0Z',mS:'M50 81 L72 78'},
{id:'anxious',label:'Anxious',top:'#F3EBFF',mid:'#D0B8F1',bot:'#8A5FB8',ink:'#3A1F58',eS:'M38 50 Q45 45 53 49 M67 49 Q75 45 82 50',eF:dots(61,4.8,6),c:cat(58.6),mS:'M44 83 q4 -4 8 0 t8 0 t8 0 t8 0',x:DROP(99,24,1),xFill:'#8EC3F0'},
{id:'stressed',label:'Stressed',top:'#FFE6E1',mid:'#F5AA9E',bot:'#CF5A49',ink:'#5A1C14',eS:'M37 50 L53 56 M83 50 L67 56',eF:dots(64,4.5,5),mS:'M42 83 l6 -4 l6 4 l6 -4 l6 4 l6 -4 l6 4',x:DROP(99,20,1)+' '+DROP(18,36,0.7),xFill:'#8EC3F0'},
{id:'sad',label:'Sad',top:'#E6EDF7',mid:'#AFC2DD',bot:'#5A7898',ink:'#1E3448',eS:'M38 53 L52 49 M82 53 L68 49',eF:dots(63,4.6,5.6),c:cat(60.6),mS:'M46 87 Q60 75 74 87',x:DROP(80,68,0.75),xFill:'#7FB6EE'},
{id:'angry',label:'Angry',top:'#FFE0D8',mid:'#F29181',bot:'#BF3925',ink:'#4A1008',eS:'M37 49 L54 57 M83 49 L66 57',eF:dots(65,4.6,4.6),mS:'M46 87 Q60 77 74 87',xs:'M95 22 q-5 -5 0 -10 q5 -5 0 -10 M106 28 q-5 -5 0 -10 q5 -5 0 -10',xc:'#BF3925'}
];
const normMood=(d)=>({eS:'',eF:'',ec:d.ink,c:'',mS:'',mF:'',x:'',xFill:'none',xs:'',xc:d.ink,bl:'',blush:'none',...d});

window.Mira = window.Mira || {};
Mira.MOODS = MOODS.map(normMood);
