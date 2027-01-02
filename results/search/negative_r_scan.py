# Generators that a single branch with r < 0 alone connects, in every PGLib file: PGLIB_DIR=/path/to/pglib-opf-23.07 python3 results/search/negative_r_scan.py
import re,glob,os,sys
D=os.environ['PGLIB_DIR']
def mat(t,n):
    m=re.search(r'mpc\.%s\s*=\s*\[(.*?)\];'%n,t,re.S)
    out=[]
    for l in m.group(1).split('\n'):
        l=l.split('%')[0].replace(';',' ').split()
        if l: out.append([float(x) for x in l])
    return out
sys.setrecursionlimit(10**6)
for f in sorted(glob.glob(D+'/**/*.m',recursive=True)):
    t=open(f).read(); name=os.path.basename(f)[10:-2]
    try: gen=mat(t,'gen'); br=mat(t,'branch'); bus=mat(t,'bus')
    except AttributeError: continue
    on=[b for b in br if b[10]>0]
    neg=sum(b[2]<0 for b in on)
    if not neg: continue
    adj={int(b[0]):[] for b in bus}
    for i,b in enumerate(on):
        adj[int(b[0])].append((int(b[1]),i)); adj[int(b[1])].append((int(b[0]),i))
    G={}
    for g in gen:
        if g[7]>0 and g[3]-g[4]>1e-6: G[int(g[0])]=G.get(int(g[0]),0)+1
    # iterative bridge search with subtree sizes
    idx={};low={};size={};gc={};cand=[];k=0
    for s in adj:
        if s in idx: continue
        st=[(s,-1,iter(adj[s]))];idx[s]=low[s]=k;k+=1;size[s]=1;gc[s]=G.get(s,0);comp=[];br_=[]
        while st:
            u,pe,it=st[-1]
            for v,e in it:
                if e==pe: continue
                if v in idx: low[u]=min(low[u],idx[v])
                else:
                    idx[v]=low[v]=k;k+=1;size[v]=1;gc[v]=G.get(v,0);st.append((v,e,iter(adj[v])));break
            else:
                st.pop()
                if st:
                    p=st[-1][0];low[p]=min(low[p],low[u]);size[p]+=size[u];gc[p]+=gc[u]
                    if low[u]>idx[p] and on[pe][2]<0: br_.append((u,pe))
        for u,e in br_:
            n,g=size[u],gc[u]
            if n>size[s]/2: n,g=size[s]-n,gc[s]-g
            if g: cand.append((n,g))
    print('%-32s buses %6d  r<0 %4d  behind one r<0 branch: %3d (single bus %d)'%(name,len(bus),neg,len(cand),sum(n==1 for n,g in cand)))
