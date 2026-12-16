import bpy,sys,math,json
from mathutils import Vector, Quaternion
exec(open('/tmp/proc/pipe.py').read().split("for c in cfg: run(c)")[0].replace("cfg = json.loads(sys.argv[1])","cfg=[]"))
c={"src":"kaiju_monster_model_-_fire_version_meshy_6.glb","out":"city/kaiju.glb","fit":["h",6.5],"origin":"bottom","noexport":1,"tex":1024}
run(c)
sc=bpy.context.scene
for o in list(sc.objects):
    if o.type=='CAMERA': bpy.data.objects.remove(o)
meshes=[o for o in sc.objects if o.type=='MESH']
me=bake(meshes,None)
B={ # name: (head, tail, parent)
 'hips':((0,-0.5,2.6),(0,-0.7,3.4),None),
 'chest':((0,-0.7,3.4),(0,-1.1,4.5),'hips'),
 'neck':((0,-1.1,4.5),(0,-1.7,5.2),'chest'),
 'head':((0,-1.7,5.2),(0,-2.9,5.4),'neck'),
 'tail1':((0,-0.2,2.5),(0,0.9,1.8),'hips'),
 'tail2':((0,0.9,1.8),(0,1.9,1.15),'tail1'),
 'tail3':((0,1.9,1.15),(0,3.0,0.9),'tail2'),
}
for s,n in ((1,'L'),(-1,'R')):
    B['thigh'+n]=((0.75*s,-0.6,2.5),(1.0*s,-1.1,1.4),'hips')
    B['shin'+n]=((1.0*s,-1.1,1.4),(1.25*s,-1.3,0.3),'thigh'+n)
    B['foot'+n]=((1.25*s,-1.3,0.3),(1.3*s,-2.0,0.1),'shin'+n)
    B['arm'+n]=((1.3*s,-1.1,4.2),(1.85*s,-1.3,3.25),'chest')
    B['fore'+n]=((1.85*s,-1.3,3.25),(1.9*s,-1.5,2.4),'arm'+n)
arm=bpy.data.armatures.new('rig'); ao=bpy.data.objects.new('rig',arm); sc.collection.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for k,(h,t,p) in B.items():
    b=arm.edit_bones.new(k); b.head=h; b.tail=t
for k,(h,t,p) in B.items():
    if p: arm.edit_bones[k].parent=arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
def segd(p,a,b):
    a=Vector(a); b=Vector(b); ab=b-a; t=max(0,min(1,(p-a).dot(ab)/ab.length_squared)); return (p-(a+ab*t)).length
groups={k:me.vertex_groups.new(name=k) for k in B}
reg={}
for v in me.data.vertices:
    p=v.co; x,y,z=p
    side='L' if x>0 else 'R'
    REG={'armL':['armL','foreL'],'armR':['armR','foreR'],'legL':['thighL','shinL','footL'],'legR':['thighR','shinR','footR'],'tail':['tail1','tail2','tail3'],'body':['hips','chest','neck','head']}
    best=min(B, key=lambda k: segd(p,B[k][0],B[k][1]))
    r=next(k for k,l in REG.items() if best in l); reg[v.index]=r
    cand=[best]+([B[best][2]] if B[best][2] else [])+[k for k in B if B[k][2]==best and (k in REG[r] or r=='body' and k in REG['body'])]
    ds={k:segd(p,B[k][0],B[k][1]) for k in cand}
    ws={k:1.0/(d+0.05)**4 for k,d in ds.items()}
    s=sum(ws.values())
    for k,w in ws.items():
        if w/s>0.02: groups[k].add([v.index],w/s,'REPLACE')
import bmesh
bm=bmesh.new(); bm.from_mesh(me.data); bm.verts.ensure_lookup_table()
def isbad(f):
    rs=set(reg.get(v.index,'body') for v in f.verts)
    if len(rs)<2: return False
    if len(rs-{'body'})>1: return True
    if ('armL' in rs or 'armR' in rs) and min(v.co.z for v in f.verts)<3.6: return True
    return False
bad=[f for f in bm.faces if isbad(f)]
print('RIP',len(bad),flush=True)
bmesh.ops.delete(bm,geom=bad,context='FACES'); bm.to_mesh(me.data); bm.free()
me.parent=ao; md=me.modifiers.new('arm','ARMATURE'); md.object=ao
X=Vector((1,0,0)); Y=Vector((0,1,0)); Z=Vector((0,0,1))
def rot(pb,axis,ang):
    loc=(pb.bone.matrix_local.to_3x3().inverted()@axis).normalized()
    return Quaternion(loc,ang)
ao.animation_data_create()
def make(name,T,fn,step=2):
    act=bpy.data.actions.new(name); ao.animation_data.action=act
    for pb in ao.pose.bones: pb.rotation_mode='QUATERNION'
    for f in range(0,T+1,step):
        ph=2*math.pi*f/T
        poses=fn(ph,f/T)
        for pb in ao.pose.bones:
            q=Quaternion()
            for axis,ang in poses.get(pb.name,[]): q=q@rot(pb,axis,ang)
            pb.rotation_quaternion=q; pb.keyframe_insert('rotation_quaternion',frame=f)
            if pb.name=='hips':
                pb.location=poses.get('_hipsloc',(0,0,0)); pb.keyframe_insert('location',frame=f)
    act.use_fake_user=True
    tr=ao.animation_data.nla_tracks.new(); tr.name=name; tr.strips.new(name,0,act)
    ao.animation_data.action=None
S=math.sin; C=math.cos
def idle(ph,u):
    b=S(ph)
    return {'chest':[(X,-0.04*b)],'neck':[(X,0.03*b)],'head':[(Z,0.08*S(ph*0.5*2))],
     'tail1':[(Z,0.12*S(ph))],'tail2':[(Z,0.15*S(ph-0.8))],'tail3':[(Z,0.2*S(ph-1.6))],
     'armL':[(Y,-0.05*b)],'armR':[(Y,0.05*b)],'foreL':[(X,-0.1*b)],'foreR':[(X,-0.1*b)]}
def walk(ph,u):
    s=S(ph); c2=C(ph)
    return {'thighL':[(X,-0.45*s)],'thighR':[(X,0.45*s)],
     'shinL':[(X,0.5*max(0,-C(ph-0.6)))],'shinR':[(X,0.5*max(0,C(ph-0.6)))],
     'hips':[(Z,0.1*s)],'chest':[(Z,-0.12*s),(X,-0.05)],'head':[(Z,0.08*s)],
     'armL':[(X,0.3*s)],'armR':[(X,-0.3*s)],'foreL':[(X,-0.2)],'foreR':[(X,-0.2)],
     'tail1':[(Z,-0.2*s)],'tail2':[(Z,-0.25*S(ph-0.7))],'tail3':[(Z,-0.3*S(ph-1.4))],
     '_hipsloc':(0,0.12*abs(C(ph)),0)}
def roar(ph,u):
    e=S(min(1,u*1.6)*math.pi/2) if u<0.75 else (1-u)/0.25
    sh=0.04*S(ph*12)*e
    return {'chest':[(X,0.25*e)],'neck':[(X,0.35*e+sh)],'head':[(X,0.35*e)],
     'armL':[(Y,-0.7*e)],'armR':[(Y,0.7*e)],'foreL':[(X,-0.6*e)],'foreR':[(X,-0.6*e)],
     'tail1':[(X,-0.15*e)],'tail2':[(Z,0.2*sh*10)],'tail3':[(Z,0.3*sh*10)]}
def attack(ph,u):
    if u<0.45: e=u/0.45; a=-1.6*S(e*math.pi/2)
    elif u<0.65: e=(u-0.45)/0.2; a=-1.6+2.4*e
    else: e=(u-0.65)/0.35; a=0.8*(1-e)
    tw=0.3*(a/1.6)
    return {'armR':[(X,a)],'foreR':[(X,-0.5 if a<0 else -0.1)],'armL':[(X,-a*0.3)],
     'chest':[(Z,tw),(X,0.1 if a<0 else -0.15)],'head':[(X,0.1)],'tail1':[(Z,-tw)],'tail2':[(Z,-tw)]}
make('idle',48,idle); make('walk',32,walk); make('roar',40,roar); make('attack',30,attack)
# preview poses
sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='SINGLE'; sc.display.shading.single_color=(0.7,0.7,0.7)
sc.render.resolution_x=400; sc.render.resolution_y=400; sc.render.image_settings.file_format='JPEG'
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=8
cam.location=(22,-12,6); cam.rotation_euler=(Vector((0,0,3.2))-cam.location).to_track_quat('-Z','Y').to_euler()
for name,fr in [('idle',0),('walk',8),('walk',24),('roar',20),('attack',10),('attack',17)]:
    ao.animation_data.action=bpy.data.actions[name]; sc.frame_set(fr)
    sc.render.filepath=f"/tmp/proc/prev/kaiju_{name}_{fr}.jpg"; bpy.ops.render.render(write_still=True)
ao.animation_data.action=None
bpy.ops.object.select_all(action='SELECT')
os.makedirs('/tmp/proc/out/city',exist_ok=True)
bpy.ops.export_scene.gltf(filepath='/tmp/proc/out/city/kaiju.glb',export_format='GLB',export_image_format='JPEG',export_animations=True,export_animation_mode='NLA_TRACKS')
print("DONE",flush=True)
