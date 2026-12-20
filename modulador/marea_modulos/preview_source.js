import * as THREE from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';

const panel=document.createElement('aside');panel.id='marea-preview';
panel.innerHTML='<h2>Vista previa</h2><div id="preview-stage" aria-label="Vista previa tridimensional del mueble"></div><div id="preview-controls"><button type="button" id="preview-iso">3D</button><button type="button" id="preview-front">Frente</button><button type="button" id="preview-fit">Centrar</button></div><label class="check"><input type="checkbox" id="preview-interior"> Ver interior (ocultar frentes)</label><label class="check"><input type="checkbox" id="preview-hardware" checked> Mostrar herrajes</label><p id="preview-dims"></p><p id="preview-status" class="note" role="status">Cargando configuración…</p><p class="note">Arrastrá para girar; rueda para acercar. Vista esquemática, sin texturas. Estos controles solo cambian la vista previa. El modelo se genera al pulsar Crear o Actualizar.</p>';
document.querySelector('header').after(panel);
const stage=document.getElementById('preview-stage');const status=document.getElementById('preview-status');
let renderer,scene,camera,controls,group,timer,revision=0,lastData=null,view='iso',initialized=false;
const fronts=new Set(['Puertas','Puertas corredizas','Frentes de cajones','Manijas','Perfiles Classic','Herrajes Classic']);
function render(){if(renderer)renderer.render(scene,camera)}
function size(){if(!renderer)return;const w=stage.clientWidth,h=stage.clientHeight;if(!w||!h)return;renderer.setSize(w,h,false);const extent=camera.top;camera.left=-extent*w/h;camera.right=extent*w/h;camera.updateProjectionMatrix();render()}
try{
  renderer=new THREE.WebGLRenderer({antialias:true,alpha:false});renderer.setPixelRatio(Math.min(devicePixelRatio,2));renderer.setClearColor(0xeee8dd);stage.append(renderer.domElement);
  scene=new THREE.Scene();camera=new THREE.OrthographicCamera(-1,1,1,-1,0.1,100000);camera.up.set(0,0,1);
  scene.add(new THREE.AmbientLight(0xffffff,2));const light=new THREE.DirectionalLight(0xffffff,2.5);light.position.set(1000,-1500,2500);scene.add(light);
  group=new THREE.Group();scene.add(group);controls=new OrbitControls(camera,renderer.domElement);controls.enablePan=false;controls.addEventListener('change',render);
  new ResizeObserver(size).observe(stage);
}catch(error){status.textContent='No se pudo iniciar la vista 3D. Podés seguir configurando y crear el módulo. Probá actualizar el controlador gráfico.';}
function clear(){if(!group)return;while(group.children.length){const obj=group.children[0];group.remove(obj);obj.traverse(o=>{o.geometry?.dispose();if(Array.isArray(o.material))o.material.forEach(m=>m.dispose());else o.material?.dispose()})}}
function fit(){
  if(!lastData||!renderer||!stage.clientWidth||!stage.clientHeight)return;
  const {width:w,height:h,depth:d}=lastData;const center=new THREE.Vector3(w/2,d/2,h/2);
  const radius=Math.sqrt(w*w+h*h+d*d)/2;
  controls.target.copy(center);camera.position.copy(center).add(view==='front'?new THREE.Vector3(0,-radius*4,0):new THREE.Vector3(radius*2,-radius*4,radius*1.8));
  camera.zoom=1;camera.top=radius*1.2/Math.min(1,stage.clientWidth/stage.clientHeight);camera.bottom=-camera.top;camera.lookAt(center);controls.update();size();
}
function draw(){
  if(!renderer||!lastData)return;clear();
  const interior=document.getElementById('preview-interior').checked;const hardware=document.getElementById('preview-hardware').checked;
  for(const part of lastData.parts){
    if(interior&&fronts.has(part.tag))continue;
    if(part.role==='hardware'&&!hardware)continue;
    const color=part.role==='hardware'?(part.material==='Negro'?0x292929:0x88949a):(String(part.material).toLowerCase().includes('blanco')?0xeeeae2:0xae8b63);
    if(part.primitives){
      const assembly=new THREE.Group();assembly.position.set(...part.pos);assembly.rotation.z=part.rotation_z||0;group.add(assembly);
      for(const primitive of part.primitives){
        let geometry,position,quaternion;
        if(primitive.kind==='box'){geometry=new THREE.BoxGeometry(...primitive.size);position=primitive.pos.map((v,i)=>v+primitive.size[i]/2)}
        else {const a=new THREE.Vector3(...primitive.a),b=new THREE.Vector3(...primitive.b),direction=b.clone().sub(a),length=direction.length();
          geometry=new THREE.CylinderGeometry(primitive.radius,primitive.radius,length,16,1,primitive.kind==='tube');position=a.clone().add(b).multiplyScalar(.5).toArray();quaternion=new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0,1,0),direction.normalize());
          if(primitive.kind==='tube'){
            const inner=new THREE.Mesh(new THREE.CylinderGeometry(primitive.inner,primitive.inner,length,16,1,true),new THREE.MeshLambertMaterial({color:0x596168,side:THREE.DoubleSide}));inner.position.set(...position);inner.quaternion.copy(quaternion);assembly.add(inner);
          }
        }
        const mesh=new THREE.Mesh(geometry,new THREE.MeshLambertMaterial({color:primitive.color||color,side:THREE.DoubleSide}));mesh.position.set(...position);if(quaternion)mesh.quaternion.copy(quaternion);assembly.add(mesh);
      }
      continue;
    }
    const segments=part.segments||[[[0,0,0],part.size]];
    for(const [offset,dim] of segments){
      let geometry;
      if(part.shape==='oval'){geometry=new THREE.CylinderGeometry(.5,.5,1,24);geometry.rotateZ(-Math.PI/2);geometry.scale(...dim)}
      else if(part.footprint){
        const shape=new THREE.Shape(part.footprint.map(p=>new THREE.Vector2(...p)));
        geometry=new THREE.ExtrudeGeometry(shape,{depth:dim[2],bevelEnabled:false,steps:1});
        geometry.translate(-dim[0]/2,-dim[1]/2,-dim[2]/2);
      }else if(part.outline){
        const shape=new THREE.Shape(part.outline.map(p=>new THREE.Vector2(...p)));
        geometry=new THREE.ExtrudeGeometry(shape,{depth:dim[0],bevelEnabled:false,steps:1});
        geometry.applyMatrix4(new THREE.Matrix4().set(0,0,1,0, 1,0,0,0, 0,1,0,0, 0,0,0,1));
        geometry.translate(-dim[0]/2,-dim[1]/2,-dim[2]/2);
      }else geometry=new THREE.BoxGeometry(...dim);
      const base=new THREE.MeshLambertMaterial({color});let material=base;
      if(part.role==='panel'&&lastData.bands&&!part.outline&&!part.footprint){material=['x+','x-','y+','y-','z+','z-'].map(code=>new THREE.MeshLambertMaterial({color:part.edges.includes(code)?0xdc6e1e:color}));base.dispose()}
      const mesh=new THREE.Mesh(geometry,material);const angle=part.rotation_z||0,c=Math.cos(angle),s=Math.sin(angle),cx=offset[0]+dim[0]/2,cy=offset[1]+dim[1]/2;mesh.position.set(part.pos[0]+cx*c-cy*s,part.pos[1]+cx*s+cy*c,part.pos[2]+offset[2]+dim[2]/2);mesh.rotation.z=angle;
      const edge=new THREE.LineSegments(new THREE.EdgesGeometry(geometry),new THREE.LineBasicMaterial({color:0x544b40,transparent:true,opacity:.55}));mesh.add(edge);group.add(mesh);
    }
  }
  render();
}
window.MareaPreview={
 receive(data){
   if(data.id!==revision)return;
   window.MareaEditor?.receive(data);
   if(data.error){panel.classList.add('stale');status.textContent='Vista sin actualizar: '+data.error;return}
   const changed=!lastData||['width','height','depth'].some(k=>Number(data[k])!==Number(lastData[k]));
   lastData=data;panel.classList.remove('stale');
   document.getElementById('preview-dims').textContent=`Ancho ${data.width} × alto ${data.height} × profundidad ${data.depth} mm`;
   if(!renderer)return;
   draw();if(changed||!initialized){fit();initialized=true}
   status.textContent='Vista actualizada.';
 },
 schedule(){
   window.MareaEditor?.pending();clearTimeout(timer);const id=++revision;panel.classList.add('stale');status.textContent='Actualizando…';
   timer=setTimeout(()=>{
     if(!document.getElementById('form').checkValidity()){status.textContent='Completá los campos pendientes para actualizar la vista.';window.MareaEditor?.invalid(status.textContent);return}
     if(window.sketchup?.preview_model)window.sketchup.preview_model(JSON.stringify({id,parameters:window.formData()}));
     else status.textContent='Abrí el generador desde SketchUp para ver tu configuración.';
   },350);
 }
};
const originalLoad=window.loadForm;window.loadForm=function(...args){originalLoad(...args);window.MareaPreview.schedule()};
for(const event of ['input','change'])document.getElementById('form').addEventListener(event,()=>window.MareaPreview.schedule());
document.getElementById('reset_edges').addEventListener('click',()=>window.MareaPreview.schedule());
for(const id of ['preview-interior','preview-hardware'])document.getElementById(id).addEventListener('change',draw);
document.getElementById('preview-iso').onclick=()=>{view='iso';fit()};document.getElementById('preview-front').onclick=()=>{view='front';fit()};document.getElementById('preview-fit').onclick=fit;
window.addEventListener('unload',()=>{clearTimeout(timer);controls?.dispose();clear();renderer?.dispose()});
