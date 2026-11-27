"""Rebuild the three in-between turn strips from the original transparent artwork.

Run with Python, Pillow and NumPy. The macOS app ships the finished strips.
Coordinates below are measured on the original, left-facing image.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ART = Path(__file__).resolve().parents[1] / "Resources"
SIZE, STEPS, COLUMNS = 192, 33, 11

# Horizontal landmarks follow the outline, the edges of each eye and the mouth.
# The matching vertical line passes through both eyes. The silhouette supplies the other two rows.
FISH = {
    "F01": dict(
        landmarks=[-.015,.105,.211,.273,.330,.363,.433,.498,.562,.665,.800],
        eyes=[.327,.326,.327,.327,.330,.354,.400,.409,.410,.440,.44],
        mouth=(.363,.443,.064,.069,.18), pivot=(.766,.52),
        cut=[(0,.95),(.30,.829),(.42,.773),(.51,.794),(.62,.774),(.70,.805),(.77,.88),(1,1.05)]),
    "F08": dict(
        landmarks=[-.006,.260,.381,.417,.452,.498,.592,.627,.661,.796,1.006],
        eyes=[.187,.212,.250,.252,.255,.293,.342,.345,.348,.390,.39],
        mouth=(.500,.395,.078,.090,.27), pivot=(.295,.67), vertical=True,
        cut=[(0,1.04),(.17,.80),(.225,.664),(.265,.646),(.302,.688),(.37,.716),(.453,.752),(.51,1.03),(1,1.04)]),
}


def ease(t):
    f = np.clip(t, 0, 1)
    return f*f*(3-2*f)


def sample(texture, x, y):
    h, w = texture.shape[:2]
    xx, yy = x*(w-1), y*(h-1)
    x0 = np.clip(np.floor(xx).astype(int),0,w-2)
    y0 = np.clip(np.floor(yy).astype(int),0,h-2)
    fx, fy = np.clip(xx-x0,0,1)[...,None], np.clip(yy-y0,0,1)[...,None]
    top = texture[y0,x0]*(1-fx) + texture[y0,x0+1]*fx
    bottom = texture[y0+1,x0]*(1-fx) + texture[y0+1,x0+1]*fx
    return (top*(1-fy)+bottom*fy)*((x>=0)&(x<=1)&(y>=0)&(y<=1))[...,None]


def extend(x, knots, values):
    """Interpolate through the landmarks and continue beyond the outer contour."""
    result = np.interp(x,knots,values)
    result += np.minimum(0,x-knots[0])*(values[1]-values[0])/(knots[1]-knots[0])
    result += np.maximum(0,x-knots[-1])*(values[-1]-values[-2])/(knots[-1]-knots[-2])
    return result


def contour_distance(alpha):
    """A bounded signed distance keeps mismatched fin outlines solid as the side changes."""
    mask = Image.fromarray(np.uint8(alpha>0.45)*255)
    inside, outside = mask, mask
    distance = np.zeros(alpha.shape,dtype=np.float32)
    for _ in range(28):
        distance += np.asarray(inside)/255-(1-np.asarray(outside)/255)
        inside = inside.filter(ImageFilter.MinFilter(3))
        outside = outside.filter(ImageFilter.MaxFilter(3))
    return distance


def face(body, design, p, xx, yy, bounds):
    source = np.array(design["landmarks"])
    mirror = 1-source[::-1]
    head = p+0.042*np.sin(np.pi*p)
    target = source*(1-head)+mirror*head
    width, height = 1.0, 1.0
    target = 0.5+(target-0.5)*width
    u = xx[0]
    near, far = extend(u,target,source), 1-extend(u,target,mirror)
    top, bottom = bounds
    cols = np.linspace(0,1,len(top))

    def rows(at):
        upper, lower = np.interp(at,cols,top), np.interp(at,cols,bottom)
        eye = np.clip(np.interp(at,source,design["eyes"]),upper+0.16*(lower-upper),upper+0.78*(lower-upper))
        return upper,eye,lower

    a, b = rows(near), rows(far)
    ytop, center, ybottom = [0.5+(v*(1-head)+w*head-0.5)*height for v,w in zip(a,b)]
    above = (yy-center)/np.maximum(0.0005,center-ytop)
    below = (yy-center)/np.maximum(0.0005,ybottom-center)

    def project(x, rows):
        t, eye, bot = rows
        sy = eye + np.where(yy<center,above*(eye-t),below*(bot-eye))
        return sample(body,np.broadcast_to(x,sy.shape),sy)

    # As the nose rotates, one cheek comes into view while the other recedes.
    # Sweep the join across registered features rather than dissolving two faces over one another.
    seam = -0.14+1.28*ease((p-0.085)/0.83)
    blend = ease(0.5+(seam-u)/0.20)[None,:,None]
    painted = project(near,a)*(1-blend)+project(far,b)*blend
    coverage = painted[:,:,3:4].copy()
    mixed = 4*blend*(1-blend)
    contour = ease(0.5+painted[:,:,4:5]*0.65)
    painted = painted[:,:,:4]*((1-mixed)+mixed*contour/np.maximum(coverage,1.e-8))
    # Keep the painted smile in one piece through the frontal view.
    mx,my,rx,ry,slope = design["mouth"]
    cx = np.interp(mx,source,target)
    dx,dy = (xx-cx)/width,(yy-(0.5+(my-0.5)*height))/height
    soft = ease((1.45-(dx/rx)**2-(dy/ry)**2)/0.50)*np.sin(np.pi*p)**2
    smile = sample(body[:,:,:4],mx+dx,my+dy+dx*slope)
    return painted*(1-soft[...,None])+smile*soft[...,None]


def render(name, design):
    original = Image.open(ART/(name+".png")).convert("RGBA")
    src = np.array(original,dtype=np.float32)/255
    src[:,:,:3] *= src[:,:,3:4]
    h, w = src.shape[:2]
    ysrc, xsrc = np.mgrid[0:1:complex(h),0:1:complex(w)]
    vertical = design.get("vertical",False)
    cut = np.array(design["cut"])
    across, along = (xsrc,ysrc) if vertical else (ysrc,xsrc)
    tail_mask = ease((along-np.interp(across,cut[:,0],cut[:,1]))*w+0.5)
    overlap = 0.084 if vertical else 0.026
    underlap = ease((along-np.interp(across,cut[:,0],cut[:,1])+overlap)*w+0.5)
    tail = src*underlap[:,:,None]
    body = src*(1-tail_mask[:,:,None])
    px, py = design["pivot"]
    opaque = body[:,:,3]>0.20
    valid_cols = opaque.any(axis=0)
    columns = xsrc[0]
    top = np.interp(columns,columns[valid_cols],np.argmax(opaque[:,valid_cols],axis=0)/(h-1))
    bottom = np.interp(columns,columns[valid_cols],1-np.argmax(opaque[::-1,valid_cols],axis=0)/(h-1))
    kernel = np.exp(-0.5*(np.arange(-30,31)/10.5)**2)
    kernel /= kernel.sum()
    # The vertical registration follows the body mass. Fine spikes and fin edges keep their contours.
    envelope = lambda v: np.convolve(np.pad(v,30,mode="edge"),kernel,mode="valid")
    bounds = 0.47*envelope(top)-0.025, 0.47*envelope(bottom)+0.555
    body = np.dstack((body,contour_distance(body[:,:,3])))
    height = round(SIZE*h/w)
    yy,xx = np.mgrid[0:1:complex(height*2),0:1:complex(SIZE*2)]
    sheet = Image.new("RGBA",(COLUMNS*SIZE,3*height))
    for i in range(STEPS):
        p = i/(STEPS-1)
        if i in (0,STEPS-1):
            frame = original if i==0 else original.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        else:
            swing = np.sin(np.pi*p)
            body_frame = face(body,design,p,xx,yy,bounds)
            # The fin rotates about the peduncle behind the body and follows the nose with a delay.
            tr = p-0.115*swing
            yaw = np.cos(np.pi*tr)
            rootx = px + (1-2*px)*(p-0.055*swing)
            if vertical:
                sy = py+(yy-py)/(1-0.37*np.sin(np.pi*tr)**2)
                length = np.clip((sy-py)/(1-py),0,1)
                bend = 0.058*np.sin(np.pi*tr)*np.sin(np.pi*length)
                width = 0.31+0.69*abs(yaw)
                u = (xx-rootx-bend)/width
                blend = ease((tr-0.44)/0.12)
                tail_frame = (1-blend)*sample(tail,px+u,sy)+blend*sample(tail,px-u,sy)
            elif abs(yaw)>0.035:
                fin_turn = tr
                fin_yaw = np.cos(np.pi*fin_turn)
                divisor = np.where(fin_yaw>=0,1,-1)*np.maximum(abs(fin_yaw),0.025)
                sx = px+(xx-rootx)/divisor
                length = np.clip((sx-px)/(1-px),0,1)
                bend = np.sin(2*np.pi*fin_turn)*length*length*0.095
                thickness = 1-0.67*np.sin(np.pi*fin_turn)**2*(0.60+0.40*length)
                sy = py+(yy-py-bend)/thickness
                tail_frame = sample(tail,sx,sy)*np.asarray(ease(abs(fin_yaw)/0.19))[...,None]
            else:
                tail_frame = 0
            rgba = body_frame+tail_frame*(1-body_frame[:,:,3:4])
            rgba[:,:,:3] /= np.maximum(rgba[:,:,3:4],1.e-8)
            frame = Image.fromarray(np.uint8(np.clip(rgba*255+0.5,0,255)))
            # Only the connected silhouette belongs to the fish. Preserve its antialiased edge.
            mask = frame.getchannel("A").point(lambda a: 255 if a>36 else 0)
            middle = int((design["mouth"][0]+(1-2*design["mouth"][0])*p)*(frame.width-1))
            seed = (middle,int(design["mouth"][1]*(frame.height-1)))
            if mask.getpixel(seed)==255:
                ImageDraw.floodfill(mask,seed,128)
                attached = mask.point(lambda a: 255 if a==128 else 0).filter(ImageFilter.MaxFilter(5))
                frame = Image.composite(frame,Image.new("RGBA",frame.size),attached)
        slot = (i%COLUMNS*SIZE,i//COLUMNS*height)
        sheet.paste(frame.resize((SIZE,height),Image.Resampling.LANCZOS),slot)
    sheet.save(ART/(name+"-turn.png"),optimize=True)


if __name__=="__main__":
    from GoldfishCel import render_goldfish
    render_goldfish(ART)
    for species, rig in FISH.items():
        render(species,rig)
