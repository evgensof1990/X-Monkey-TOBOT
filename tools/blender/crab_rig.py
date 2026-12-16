import bpy,sys,math,json,os
from mathutils import Vector, Quaternion
os.environ['SRC']='/tmp/m3d/'
exec(open('/tmp/proc/pipe.py').read().split("for c in cfg: run(c)")[0].replace("cfg = json.loads(sys.argv[1])","cfg=[]"))
c={"src":"gunslinger_crab_mech_v1.2.glb","out":"sea/crab.glb","rot":[0,0,90],"fit":["w",1.9],"origin":"bottom","tris":12000,"tex":1024,"noexport":1}
run(c)
sc=bpy.context.scene
for o in list(sc.objects):
    if o.type=='CAMERA': bpy.data.objects.remove(o)
me=bake([o for o in sc.objects if o.type=='MESH'],None)
vs=me.data.vertices
zs=[v.co.z for v in vs]; H=max(zs)
xs=[v.co.x for v in vs]; ys=[v.co.y for v in vs]
print('bounds',min(xs),max(xs),min(ys),max(ys),H,flush=True)
HIP=H*0.47
# ноги: вершины ниже корпуса и в стороне от оси
legv={1:[],-1:[]}
for v in vs:
    if v.co.z<HIP and abs(v.co.y)>0.12:
        legv[1 if v.co.y>0 else -1].append(v)
# 3 ноги с каждой стороны: k-means по x
legs=[]
for s,L in legv.items():
    xsL=sorted(v.co.x for v in L)
    cs=[xsL[int(len(xsL)*q)] for q in (0.15,0.5,0.85)]
    for it in range(15):
        g=[[],[],[]]
        for v in L: g[min(range(3),key=lambda i:abs(v.co.x-cs[i]))].append(v)
        cs=[sum(v.co.x for v in gg)/max(1,len(gg)) for gg in g]
    for i in range(3):
        gg=g[i]
        if not gg: continue
        top=max(gg,key=lambda v:v.co.z).co
        hip=Vector((cs[i], top.y*0.6, HIP))
        legs.append((f'leg{"L" if s>0 else "R"}{i}',hip,gg,s,i))
print('legs',[(n,round(h.x,2),round(h.y,2),len(g)) for n,h,g,s,i in legs],flush=True)
arm=bpy.data.armatures.new('rig'); ao=bpy.data.objects.new('rig',arm); sc.collection.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
r=arm.edit_bones.new('body'); r.head=(0,0,HIP); r.tail=(0,0,H)
for n,h,g,s,i in legs:
    b=arm.edit_bones.new(n); b.head=h; b.tail=(h.x, h.y+0.3*s, 0.0); b.parent=r
bpy.ops.object.mode_set(mode='OBJECT')
gb=me.vertex_groups.new(name='body')
gl={n:me.vertex_groups.new(name=n) for n,h,g,s,i in legs}
inleg=set()
for n,h,g,s,i in legs:
    gl[n].add([v.index for v in g],1.0,'REPLACE'); inleg.update(v.index for v in g)
gb.add([v.index for v in vs if v.index not in inleg],1.0,'REPLACE')
me.parent=ao; md=me.modifiers.new('arm','ARMATURE'); md.object=ao
X=Vector((1,0,0)); Z=Vector((0,0,1))
def rot(pb,axis,ang):
    loc=(pb.bone.matrix_local.to_3x3().inverted()@axis).normalized(); return Quaternion(loc,ang)
ao.animation_data_create()
def make(name,T,fn):
    act=bpy.data.actions.new(name); ao.animation_data.action=act
    for pb in ao.pose.bones: pb.rotation_mode='QUATERNION'
    for f in range(0,T+1,2):
        ph=2*math.pi*f/T
        for pb in ao.pose.bones:
            q=Quaternion(); loc=Vector()
            for axis,ang in fn(pb.name,ph): q=q@rot(pb,axis,ang)
            pb.rotation_quaternion=q; pb.keyframe_insert('rotation_quaternion',frame=f)
            if pb.name=='body':
                pb.location=Vector((0, 0.04*math.sin(2*ph), 0)); pb.keyframe_insert('location',frame=f)
    tr=ao.animation_data.nla_tracks.new(); tr.name=name; tr.strips.new(name,0,act); ao.animation_data.action=None
def walk(n,ph):
    if n=='body': return [(X,0.04*math.sin(2*ph))]
    s=1 if n[3]=='L' else -1; i=int(n[4])
    grp=(i+(0 if s>0 else 1))%2   # «треножник»: ноги через одну
    p=ph+(math.pi if grp else 0)
    return [(Z,0.35*math.sin(p)),(X,-s*0.3*max(0,math.cos(p)))]
def idle(n,ph):
    if n=='body': return [(X,0.02*math.sin(ph))]
    s=1 if n[3]=='L' else -1; i=int(n[4])
    return [(X,-s*0.05*math.sin(ph+i))]
make('walk',20,walk); make('idle',48,idle)
sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'
sc.render.resolution_x=400; sc.render.resolution_y=300; sc.render.image_settings.file_format='JPEG'
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
cam.location=(3,-5,3); cam.rotation_euler=(Vector((0,0,0.6))-cam.location).to_track_quat('-Z','Y').to_euler()
for tr in ao.animation_data.nla_tracks: tr.mute=(tr.name!='walk')
for fr in (0,5,10,15):
    sc.frame_set(fr); sc.render.filepath=f'/tmp/proc/prev/crab_{fr}.jpg'; bpy.ops.render.render(write_still=True)
for tr in ao.animation_data.nla_tracks: tr.mute=False
bpy.data.objects.remove(cam)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath='/tmp/proc/out/sea/crab.glb',export_format='GLB',export_image_format='JPEG',export_animations=True,export_animation_mode='NLA_TRACKS')
print('DONE',flush=True)
