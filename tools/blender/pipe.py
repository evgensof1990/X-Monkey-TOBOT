import bpy, sys, os, math, json, mathutils
from mathutils import Vector, Euler
cfg = json.loads(sys.argv[1])
SRC='/tmp/m3d/'
def bounds(objs):
    mn=Vector((1e9,)*3); mx=-mn
    dg=bpy.context.evaluated_depsgraph_get()
    for o in objs:
        oe=o.evaluated_get(dg)
        for c in oe.bound_box:
            w=o.matrix_world@Vector(c)
            mn=Vector(map(min,mn,w)); mx=Vector(map(max,mx,w))
    return mn,mx
def tris(o): return sum(len(p.vertices)-2 for p in o.data.polygons)
def bake(meshes, root):
    sc=bpy.context.scene
    dg=bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        if any(m.type=='ARMATURE' for m in o.modifiers):
            nm=bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
            o.modifiers.clear(); o.data=nm
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes:
        mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw
        o.select_set(True)
    for o in list(sc.objects):
        if o.type=='ARMATURE': bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if len(meshes)>1: bpy.ops.object.join()
    for o in list(sc.objects):
        if o.type=='EMPTY': bpy.data.objects.remove(o)
    return bpy.context.view_layer.objects.active
def chain(c, meshes, root):
    ch=c['chain']; n=ch.get('n',6)
    me=bake(meshes, root)
    vs=me.data.vertices
    print('BAKED',[m.name if m else None for m in me.data.materials],[u.name for u in me.data.uv_layers],flush=True)
    xmin=min(v.co.x for v in vs); xmax=max(v.co.x for v in vs); L=xmax-xmin
    head=xmax-L*ch.get('stiff',0.3)   # передняя часть тела не гнётся
    arm=bpy.data.armatures.new('rig'); ao=bpy.data.objects.new('rig',arm); bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
    seg=(head-xmin)/n; prev=None
    b0=arm.edit_bones.new('b0'); b0.head=(xmax,0,0); b0.tail=(head,0,0); prev=b0
    for i in range(1,n+1):
        b=arm.edit_bones.new(f'b{i}'); b.head=(head-(i-1)*seg,0,0); b.tail=(head-i*seg,0,0); b.parent=prev; b.use_connect=True; prev=b
    bpy.ops.object.mode_set(mode='OBJECT')
    groups=[me.vertex_groups.new(name=f'b{i}') for i in range(n+1)]
    for v in vs:
        if v.co.x>=head: groups[0].add([v.index],1.0,'REPLACE'); continue
        f=(head-v.co.x)/seg+0.5; i=int(f); t=f-i
        i0=min(i,n); i1=min(i+1,n)
        groups[i0].add([v.index],1-t,'ADD'); groups[i1].add([v.index],t,'ADD')
    me.parent=ao; md=me.modifiers.new('arm','ARMATURE'); md.object=ao
    act=bpy.data.actions.new(ch.get('name','swim')); ao.animation_data_create(); ao.animation_data.action=act
    T=ch.get('frames',36); amp=ch.get('amp',0.35)
    for b in ao.pose.bones: b.rotation_mode='XYZ'
    for fr in range(0,T+1,3):
        ph=2*math.pi*fr/T
        for i,b in enumerate(ao.pose.bones):
            if i==0: b.rotation_euler=(0,0,0)
            else:
                k=(i/n)**1.0
                b.rotation_euler=(0, 0, amp*k*math.sin(ph - i*0.8)*(1.0/n)*3)
            b.keyframe_insert('rotation_euler',frame=fr)
    bpy.context.scene.frame_end=T
def run(c):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC+c['src'])
    sc=bpy.context.scene
    keep=c.get('keep'); drop=c.get('drop',[])
    for o in list(sc.objects):
        if o.type=='MESH' and ((keep and o.name not in keep) or o.name in drop or o.name=='Icosphere'):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        if c.get('anims') is not None and not any(k in a.name for k in c['anims']):
            bpy.data.actions.remove(a)
    meshes=[o for o in sc.objects if o.type=='MESH']
    total=sum(tris(o) for o in meshes)
    tgt=c.get('tris')
    if tgt and total>tgt:
        r=tgt/total
        for o in meshes:
            m=o.modifiers.new('dec','DECIMATE'); m.ratio=max(0.02,r); m.use_collapse_triangulate=True
            bpy.context.view_layer.objects.active=o
            with bpy.context.temp_override(object=o):
                bpy.ops.object.modifier_move_to_index(modifier='dec',index=0)
                bpy.ops.object.modifier_apply(modifier='dec')
    # textures
    mx_t=c.get('tex',1024)
    for im in bpy.data.images:
        if im.size[0]>mx_t or im.size[1]>mx_t:
            k=mx_t/max(im.size); im.scale(max(1,int(im.size[0]*k)),max(1,int(im.size[1]*k)))
    root=bpy.data.objects.new('model',None); sc.collection.objects.link(root)
    for o in list(sc.objects):
        if o is not root and o.parent is None:
            o.parent=root
    root.rotation_euler=Euler([math.radians(v) for v in c.get('rot',[0,0,0])])
    bpy.context.view_layer.update()
    meshes=[o for o in sc.objects if o.type=='MESH']
    mn,mx=bounds(meshes); size=mx-mn
    mode,val=c['fit']
    if mode=='len': k=val/size.x
    elif mode=='h': k=val/size.z
    elif mode=='w': k=val/max(size.x,size.y)
    root.scale=(k,k,k); bpy.context.view_layer.update()
    mn,mx=bounds(meshes); cen=(mn+mx)/2
    root.location=Vector((-cen.x,-cen.y,-(mn.z if c.get('origin')=='bottom' else cen.z)))
    bpy.context.view_layer.update()
    mn,mx=bounds(meshes)
    print("RESULT",c['out'],"tris",sum(tris(o) for o in meshes),"size",tuple(round(v,2) for v in mx-mn),"actions",[a.name for a in bpy.data.actions],flush=True)
    if c.get('chain'): chain(c, meshes, root); sc.frame_set(c['chain'].get('frames',36)//4)
    # preview: side (camera at -Y) and top
    r=max(mx-mn)*1.6
    sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'
    sc.render.resolution_x=400; sc.render.resolution_y=300; sc.render.image_settings.file_format='JPEG'
    cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera=cam
    for i,(loc) in enumerate([Vector((0,-r,0)),Vector((r*0.6,-r*0.6,r*0.5))]):
        cam.location=loc; cam.rotation_euler=(-loc).to_track_quat('-Z','Z' if i==0 else 'Z').to_euler()
        sc.render.filepath=f"/tmp/proc/prev/{c['out'].replace('/','_')}_{i}.jpg"; bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    if c.get('noexport'): return
    os.makedirs(os.path.dirname('/tmp/proc/out/'+c['out']),exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath='/tmp/proc/out/'+c['out'],export_format='GLB',export_image_format=c.get('fmt','JPEG'),export_animations=True,export_animation_mode='ACTIONS',export_apply=False)
for c in cfg: run(c)
