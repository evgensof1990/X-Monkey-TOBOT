import bpy,sys,math,json,os,re
from mathutils import Vector, Matrix, Quaternion
cfg=json.loads(sys.argv[1])
X12='/home/user/x-monkey-tobot/assets/models/x12_mech.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
def imp(p):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=p); return [o for o in bpy.data.objects if o not in before]
A_objs=imp(X12)
A=[o for o in A_objs if o.type=='ARMATURE'][0]
acts=[a for a in bpy.data.actions]
print('A actions',[a.name for a in acts])
B_objs=imp('/tmp/m3d/'+cfg['src'])
for a in list(bpy.data.actions):
    if a not in acts: bpy.data.actions.remove(a)
B=[o for o in B_objs if o.type=='ARMATURE'][0]
rm=[o for o in B_objs if o.type=='MESH' and (o.name=='Icosphere' or o.name in cfg.get('drop',[]))]
B_objs=[o for o in B_objs if o not in rm]
for o in rm: bpy.data.objects.remove(o)
MAP=cfg['map']  # target bone name -> x12 name
# rename B bones
for b in B.data.bones:
    if b.name in MAP: b.name=MAP[b.name]
names=[n for n in MAP.values()]
# decimate/textures
for o in B_objs:
    if o.type=='MESH' and cfg.get('tris'):
        t=sum(len(p.vertices)-2 for p in o.data.polygons)
        if t>cfg['tris']:
            m=o.modifiers.new('dec','DECIMATE'); m.ratio=cfg['tris']/t
            with bpy.context.temp_override(object=o, active_object=o):
                bpy.ops.object.modifier_move_to_index(modifier='dec',index=0); bpy.ops.object.modifier_apply(modifier='dec')
for im in bpy.data.images:
    mx=cfg.get('tex',1024)
    if max(im.size)>mx: k=mx/max(im.size); im.scale(int(im.size[0]*k),int(im.size[1]*k))
bpy.context.view_layer.update()
def height(objs):
    dg=bpy.context.evaluated_depsgraph_get(); zs=[]
    for o in objs:
        if o.type=='MESH':
            for c in o.evaluated_get(dg).bound_box: zs.append((o.matrix_world@Vector(c)).z)
    return min(zs),max(zs)
# rest poses
A.animation_data.action=None
for pb in A.pose.bones: pb.matrix_basis=Matrix()
for pb in B.pose.bones: pb.matrix_basis=Matrix()
bpy.context.view_layer.update()
def bh(ob):
    hd=(ob.matrix_world@ob.pose.bones['Head'].head).z
    ft=min((ob.matrix_world@ob.pose.bones[n].head).z for n in ['LeftToeBase','RightToeBase'])
    return ft,hd
az=bh(A); bz=bh(B)
top=B
while top.parent: top=top.parent
k=(az[1]-az[0])/(bz[1]-bz[0])*cfg.get('hk',1.0)
top.scale=top.scale*k; bpy.context.view_layer.update()
bz=bh(B); top.location.z-=(bz[0]-az[0]); bpy.context.view_layer.update()
print('scale',k,'A',az,'B',bh(B),'Bpos',B.matrix_world.translation, 'top',top.name)
def wm(ob,pb): return ob.matrix_world@pb.matrix
restA={n:wm(A,A.pose.bones[n]).to_quaternion() for n in names if n in A.pose.bones}
restB={n:wm(B,B.pose.bones[n]).to_quaternion() for n in names if n in B.pose.bones}
# direction alignment (bone Y axis) so differing rest poses (A-pose vs T-pose) map correctly
CHILD={'Hips':'Spine','Spine':'Neck','Spine1':'Neck','Spine2':'Neck','Neck':'Head','LeftShoulder':'LeftArm','LeftArm':'LeftForeArm','LeftForeArm':'LeftHand','RightShoulder':'RightArm','RightArm':'RightForeArm','RightForeArm':'RightHand','LeftUpLeg':'LeftLeg','LeftLeg':'LeftFoot','LeftFoot':'LeftToeBase','RightUpLeg':'RightLeg','RightLeg':'RightFoot','RightFoot':'RightToeBase'}
def jdir(ob,n):
    c=CHILD.get(n)
    if not c or c not in ob.pose.bones or n not in ob.pose.bones: return None
    return ((ob.matrix_world@ob.pose.bones[c].head)-(ob.matrix_world@ob.pose.bones[n].head)).normalized()
align={}
for n in restB:
    if n not in restA: continue
    da=jdir(A,n); db=jdir(B,n)
    align[n]=db.rotation_difference(da) if (cfg.get('align',True) and da is not None and db is not None and n not in ('Hips',)) else Quaternion()
hipsA0=wm(A,A.pose.bones['Hips']).to_translation(); hipsB0=wm(B,B.pose.bones['Hips']).to_translation()
order=[n for n in names if n in B.pose.bones]
# parent-first ordering
def depth(n):
    d=0; b=B.data.bones[n]
    while b.parent: d+=1; b=b.parent
    return d
order.sort(key=depth)
B.animation_data_create()
for act in acts:
    A.animation_data.action=act
    f0,f1=map(int,act.frame_range)
    nb=bpy.data.actions.new(act.name); B.animation_data.action=nb
    for pb in B.pose.bones: pb.rotation_mode='QUATERNION'; pb.matrix_basis=Matrix()
    for f in range(f0,f1+1):
        sc.frame_set(f)
        for n in order:
            pbB=B.pose.bones[n]; pbA=A.pose.bones[n]
            qA=wm(A,pbA).to_quaternion()
            q=qA@restA[n].inverted()@align[n]@restB[n]
            cur=wm(B,pbB)
            loc=cur.to_translation()
            if n=='Hips':
                loc=hipsB0+(wm(A,pbA).to_translation()-hipsA0)*k*cfg.get('hipk',1.0)
            sc_=cur.to_scale()
            Mw=Matrix.LocRotScale(loc,q,sc_)
            pbB.matrix=B.matrix_world.inverted()@Mw
            bpy.context.view_layer.update()
        for n in order:
            pbB=B.pose.bones[n]
            pbB.keyframe_insert('rotation_quaternion',frame=f)
            if n=='Hips': pbB.keyframe_insert('location',frame=f)
    nb.use_fake_user=True
    tr=B.animation_data.nla_tracks.new(); tr.name=act.name; tr.strips.new(act.name,f0,nb)
    B.animation_data.action=None
    print('done',act.name,f0,f1,flush=True)
# preview a few frames
for o in A_objs: o.hide_render=True
sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'
sc.render.resolution_x=500; sc.render.resolution_y=600; sc.render.image_settings.file_format='JPEG'
cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=(az[1]-az[0])*1.4
cam.location=(5,-9,(az[0]+az[1])/2+0.5); cam.rotation_euler=(Vector((0,0,(az[0]+az[1])/2))-cam.location).to_track_quat('-Z','Y').to_euler()
os.makedirs('/tmp/proc/prev',exist_ok=True)
sc.frame_set(0); B.animation_data.action=None
for tr in B.animation_data.nla_tracks: tr.mute=True
for pb in B.pose.bones: pb.matrix_basis=Matrix()
sc.render.filepath=f"/tmp/proc/prev/{cfg['tag']}_0rest.jpg"; bpy.ops.render.render(write_still=True)
for name,fr in cfg.get('shots',[('idle',1),('walk',10),('punch',16),('kick',20),('down',30),('cheer',20)]):
    B.animation_data.action=None
    for tr in B.animation_data.nla_tracks: tr.mute=(tr.name!=name)
    sc.frame_set(fr)
    sc.render.filepath=f"/tmp/proc/prev/{cfg['tag']}_{name}_{fr}.jpg"; bpy.ops.render.render(write_still=True)
for tr in B.animation_data.nla_tracks: tr.mute=False
B.animation_data.action=None
for o in A_objs: bpy.data.objects.remove(o)
for a in acts: bpy.data.actions.remove(a)
# rename NLA tracks to clean names
for tr in B.animation_data.nla_tracks:
    for st in tr.strips:
        if st.action: st.action.name=tr.name
bpy.ops.object.select_all(action='SELECT')
os.makedirs(os.path.dirname('/tmp/proc/out/'+cfg['out']),exist_ok=True)
bpy.ops.export_scene.gltf(filepath='/tmp/proc/out/'+cfg['out'],export_format='GLB',export_image_format='JPEG',export_animations=True,export_animation_mode='NLA_TRACKS')
print('EXPORTED',flush=True)
