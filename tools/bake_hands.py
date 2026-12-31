"""Bakes the rigged Jett hands GLB into the Roblox .mesh files in assets/hands.

Usage: python3 tools/bake_hands.py jett_hands_2.glb assets/hands   (needs numpy and Pillow)
"""
import io
import os
import sys
import json,struct,numpy as np
DT={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Glb:
    def __init__(s,p):
        d=open(p,'rb').read(); n,=struct.unpack('<I',d[12:16]); s.j=json.loads(d[20:20+n]); s.b=d[28+n:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; t=DT[a['componentType']]; c=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
        assert 'byteStride' not in v
        return np.frombuffer(s.b,t,a['count']*c,o).reshape(-1,c).copy()
    def img(s,i):
        v=s.j['bufferViews'][s.j['images'][i]['bufferView']]; o=v.get('byteOffset',0); return s.b[o:o+v['byteLength']]
def rot(q):
    x,y,z,w=np.array(q)/np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def local(n):
    m=np.eye(4); m[:3,:3]=rot(n.get('rotation',[0,0,0,1]))*np.array(n.get('scale',[1,1,1])); m[:3,3]=n.get('translation',[0,0,0]); return m
from PIL import Image
src,out=sys.argv[1:3]; os.makedirs(out,exist_ok=True)
g=Glb(src); N=g.j['nodes']; name={n['name']:i for i,n in enumerate(N)}; par={c:i for i,n in enumerate(N) for c in n.get('children',[])}
J=g.j['skins'][0]['joints']; IBM=g.acc(g.j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
def Rz(d): a=np.radians(d); m=np.eye(4); m[:2,:2]=[[np.cos(a),-np.sin(a)],[np.sin(a),np.cos(a)]]; return m
# extra flexion in degrees per joint; negative Z curls toward the palm on both hands
GRIP={'Index':(-48,-62,-35),'Middle':(-55,-68,-40),'Ring':(-58,-68,-42),'Pinky':(-60,-66,-42),'Thumb':(-8,-22,-28)}
def world(pose):
    ex={}
    if pose=='grip':
        for f,a in GRIP.items():
            for k,d in enumerate(a,1):
                for s in 'LR': ex[name[f'{s}_{f}{k}']]=Rz(d)
    c={}
    def W(i):
        if i in c: return c[i]
        n=dict(N[i])
        if n['name'] in('L_Elbow','R_Elbow'): n['rotation']=[0,0,0,1]
        m=local(n)@ex.get(i,np.eye(4)); c[i]=(W(par[i]) if i in par else np.eye(4))@m; return c[i]
    return W
def skin(side,pose):
    m=[m for m in g.j['meshes'] if m['name'].endswith('_'+side)][0]['primitives'][0]; a=m['attributes']
    p=g.acc(a['POSITION']).astype(float); nr=g.acc(a['NORMAL']).astype(float); uv=g.acc(a['TEXCOORD_0']); jn=g.acc(a['JOINTS_0']); w=g.acc(a['WEIGHTS_0']).astype(float); w/=w.sum(1,keepdims=True)
    W=world(pose); M=np.stack([W(j)@IBM[k] for k,j in enumerate(J)]); V=np.einsum('vk,vkij->vij',w,M[jn])
    H=W(name[side+'_Hand']); s=1 if side=='L' else -1
    # part frame: fingers -Y, thumb -Z, palm toward the other hand (+X left, -X right)
    F=np.diag([s,-1,-s])@np.array(H[:3,:3]/np.linalg.norm(H[:3,:3],axis=0)).T
    q=np.einsum('vij,vj->vi',V[:,:3,:3],p)+V[:,:3,3]; q=(q-H[:3,3])@F.T; n=np.einsum('vij,vj->vi',V[:,:3,:3],nr)@F.T; n/=np.linalg.norm(n,axis=1,keepdims=True)
    return q,n,uv,g.acc(m['indices']).reshape(-1,3).astype(np.uint32),V
def write(path,q,n,uv,f):
    v=np.zeros(len(q),dtype=[('p','<f4',3),('n','<f4',3),('t','<f4',2),('g','i1',4),('c','u1',4)]); v['p'],v['n'],v['t'],v['c']=q,n,uv,255
    # tangent along increasing U, orthogonal to the normal
    e1,e2=q[f[:,1]]-q[f[:,0]],q[f[:,2]]-q[f[:,0]]; d1,d2=uv[f[:,1]]-uv[f[:,0]],uv[f[:,2]]-uv[f[:,0]]; det=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=np.where(abs(det)>1e-12,1/np.where(det==0,1,det),0)[:,None]
    T=np.zeros_like(q); B=np.zeros_like(q)
    for k in range(3): np.add.at(T,f[:,k],(e1*d2[:,1:]-e2*d1[:,1:])*r); np.add.at(B,f[:,k],(e2*d1[:,:1]-e1*d2[:,:1])*r)
    T-=n*(T*n).sum(1,keepdims=True); l=np.linalg.norm(T,axis=1,keepdims=True); alt=np.cross(n,[0.3,0.5,0.8]); alt/=np.linalg.norm(alt,axis=1,keepdims=True); T=np.where(l>1e-9,T/np.maximum(l,1e-9),alt)
    v['g'][:,:3]=np.round(T*127); v['g'][:,3]=np.where((np.cross(n,T)*B).sum(1)<0,-127,127)
    open(path,'wb').write(b'version 2.00\n'+struct.pack('<HBBII',12,40,12,len(q),len(f))+v.tobytes()+f.astype('<u4').tobytes())
for side in 'LR':
    G=skin(side,'grip'); R=skin(side,'relaxed'); top,low=G[0][:,1].max(),G[0][:,1].min(); L=top-low
    for pose,(q,n,uv,f,_) in(('grip',G),('relaxed',R)):
        q=q.copy(); q[:,1]-=(top+low)/2; q/=L; e=q[f]; ng=np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]); agree=((ng*n[f].mean(1)).sum(1)>0).mean()
        fn=f'{out}/jett_{"left" if side=="L" else "right"}_{pose}.mesh'; write(fn,q,n,uv,f); print(os.path.basename(fn),os.path.getsize(fn),'min',q.min(0).round(3),'max',q.max(0).round(3),'ccw-matches-normal',round(agree,4),'finite',np.isfinite(q).all())
im=Image.open(io.BytesIO(g.img(1))).convert('RGB').resize((1024,1024),Image.LANCZOS); im.save(out+'/jett_hands.png',optimize=True); print('png',os.path.getsize(out+'/jett_hands.png'))
