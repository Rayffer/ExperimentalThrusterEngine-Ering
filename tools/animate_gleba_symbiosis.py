import cv2, numpy as np, math
cv2.setNumThreads(1)

def animate_cell(frame, old, t, light=False):
    changed=np.any(frame!=old,axis=2)
    out=frame.copy()
    for side in (0,1):
        half=changed.copy(); mid=frame.shape[1]//2
        if side==0: half[:,mid:]=False
        else: half[:,:mid]=False
        ys,xs=np.where(half)
        assert len(xs)>100
        x,y=int(xs.min()),int(ys.min()); w,h=int(xs.max()-x+1),int(ys.max()-y+1)
        assert w<=35 and h<=55,(x,y,w,h,light)
        mask=half[y:y+h,x:x+w]
        p=frame[y:y+h,x:x+w,:3].astype(np.float32)
        yy,xx=np.mgrid[:h,:w].astype(np.float32)
        phase=t+ (0.65 if x>frame.shape[1]/2 else 0)
        if light:
            # Modulate only the interior already changed by the 1.1.12 patch.
            # No new emission and no changes to the opaque silhouette/occlusion.
            edge=cv2.distanceTransform(mask.astype(np.uint8),cv2.DIST_L2,5)
            weight=np.clip(edge/4,0,1)
            # The central biological emission breathes gently; preserve zero pixels.
            pulse=1+0.07*math.sin(phase)
            result=p*(1+(pulse-1)*weight[:,:,None])
        else:
            # Separate the red organism from the olive fluid, preserving the glass and rim.
            red=p[:,:,0]-p[:,:,1]
            seed=((red>8)&(p[:,:,0]>55)&mask).astype(np.uint8)
            assert seed.sum()>10,(x,y,w,h,seed.sum())
            core=cv2.dilate(seed,np.ones((3,3),np.uint8),iterations=1)&mask.astype(np.uint8)
            background=cv2.inpaint(p.astype(np.uint8),core,2,cv2.INPAINT_TELEA).astype(np.float32)
            residual=p-background
            # inverse warp, stronger at the tentacle ends than at the body.
            cy,cx=np.average(yy,weights=seed),np.average(xx,weights=seed)
            rx=xx-cx; ry=yy-cy
            distance=np.sqrt(rx**2+ry**2)
            amplitude=np.clip(distance/12,0,1)
            dx=1.65*amplitude*np.sin(phase+ry*.16+rx*.11)+.34*math.sin(phase)
            dy=1.20*amplitude*np.sin(phase+rx*.24-ry*.09+.9)+.25*math.cos(phase)
            # slight contraction/expansion around the central body
            dx+=rx*.055*math.sin(phase+.4)
            dy+=ry*.055*math.sin(phase+.4)
            moved=cv2.remap(residual,xx-dx.astype(np.float32),yy-dy.astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT)
            # Keep the orange organism distinct, with a tiny metabolic pulse.
            moved*=1+.045*math.sin(phase+.6)
            result=background+moved
            # Limit any changes to the existing interior, including antialiased boundary.
            edge=cv2.distanceTransform(mask.astype(np.uint8),cv2.DIST_L2,5)
            weight=np.clip(edge/2,0,1)[:,:,None]
            result=p+(result-p)*weight
        result=np.clip(np.rint(result),0,255).astype(np.uint8)
        target=out[y:y+h,x:x+w,:3]; target[mask]=result[mask]
    assert np.array_equal(out[~changed],frame[~changed])
    if frame.shape[2]==4: assert np.array_equal(out[:,:,3],frame[:,:,3])
    return out
