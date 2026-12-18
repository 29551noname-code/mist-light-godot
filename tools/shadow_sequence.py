# SPDX-FileCopyrightText: 2026 29551noname-code
# SPDX-License-Identifier: MIT
# Mist Light for Godot | https://github.com/29551noname-code/mist-light-godot

"""Generate two independent periodic rank maps for the GPU's disk samples.
Uses a toroidal void-and-cluster ordering. No downloaded data or model."""
from pathlib import Path
import numpy as np
N=64
TOTAL=N*N
def ranks(seed,sigma=1.5):
    rng=np.random.default_rng(seed)
    active=np.zeros(TOTAL,dtype=bool)
    n=TOTAL//10
    active[rng.choice(TOTAL,n,replace=False)]=True
    pos=np.arange(TOTAL)
    x=pos%N
    y=pos//N
    kernel=np.exp(-.5*(np.minimum(x,N-x)**2+np.minimum(y,N-y)**2)/sigma**2).reshape(N,N)
    mass=np.zeros((N,N))
    def change(i,sign):
        mass[:]+=sign*np.roll(kernel,(int(y[i]),int(x[i])),(0,1))
    def remove():
        i=int(np.argmax(np.where(active,mass.ravel(),-1)))
        active[i]=False
        change(i,-1)
        return i
    def add():
        i=int(np.argmin(np.where(active,np.inf,mass.ravel())))
        active[i]=True
        change(i,1)
        return i
    for i in pos[active]:change(i,1)
    for _ in range(TOTAL):
        if remove()==add():break
    else:raise RuntimeError('No stable seed set')
    reference=active.copy(),mass.copy()
    rank=np.zeros(TOTAL,dtype=np.uint16)
    for i in range(n-1,-1,-1):rank[remove()]=i
    active,mass=reference
    for i in range(n,TOTAL//2):rank[add()]=i
    active=~active
    mass=kernel.sum()-mass
    for i in range(TOTAL//2,TOTAL):rank[remove()]=i
    assert np.array_equal(np.sort(rank),pos)
    for cutoff in (.15,.5,.85):
        band=(rank.reshape(N,N)<cutoff*TOTAL).astype(float)
        power=np.abs(np.fft.fft2(band-band.mean()))**2
        w=np.fft.fftfreq(N)**2
        r2=w[:,None]+w[None,:]
        ratio=power[r2<.1**2].mean()/power[r2>.3**2].mean()
        print(seed,cutoff,'low/high spatial power',round(ratio,5))
        assert ratio<.15
    return (rank*16+8).astype('<u2')

if __name__=='__main__':
    import argparse,hashlib
    parser=argparse.ArgumentParser(description="Verify the bundled disk sequence or write a new file.")
    parser.add_argument('--output',type=Path,help='Optional new file. Existing files are never overwritten.')
    args=parser.parse_args()
    data=np.stack([ranks(43138),ranks(91123)],-1).astype('<u2').tobytes()
    print('SHA256',hashlib.sha256(data).hexdigest())
    if args.output:
        with args.output.open('xb') as stream:stream.write(data)
    else:
        filename=Path(__file__).resolve().parents[1]/'addons/mist_light/disk_sequence.bin'
        if data!=filename.read_bytes():raise SystemExit('Rank maps differ')
        print('MATCH',len(data),'bytes')
