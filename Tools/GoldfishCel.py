"""Ink the cat-paw goldfish turnaround, from its approved side view to the passing drawing.

Each cubic in a side outline has the corresponding cubic in the passing pose.
The head and abdomen have one continuous outer contour. The fan socket lies
inside that contour, even on the passing drawing.
"""
import re
import math
import numpy as np
from PIL import Image, ImageDraw

INK = "#482437"
CREAM = "#ffead6"
ORANGE = "#ff893e"
PLUM = "#684455"
FOLD = "#efae88"
PINK = "#fb9492"
AA = 2
CUBIC = np.linspace(0,1,13)[1:,None]


def outline(text):
    return np.asarray([float(v) for v in re.findall(r"-?[\d.]+",text)]).reshape(-1,2)


class GoldfishCel:
    def __init__(self, turn, fan_follow):
        self.turn=turn
        self.follow=fan_follow
        self.im=Image.new("RGBA",(416*AA,284*AA))
        self.pen=ImageDraw.Draw(self.im)

    def path(self, side, passing, color, ink=None, weight=4, close=True, fin=None):
        a,b=outline(side),outline(passing)
        p=self.turn
        if fin is not None:
            # Keep the attachment on the torso's pose. Only the free tip drags.
            anchor, length = fin
            distance = np.linalg.norm(a-np.asarray(anchor),axis=1)/length
            p = p + (self.follow-p)*ease(distance)[:,None]
        k=(1-p)*a+p*b
        if len(k)%3 != 1:
            raise ValueError(side)
        points=[k[0]]
        for i in range(1,len(k),3):
            t=CUBIC; v=1-t
            points.extend(v**3*k[i-1]+3*v*v*t*k[i]+3*v*t*t*k[i+1]+t**3*k[i+2])
        xy=[(round(x*AA),round(y*AA)) for x,y in points]
        if color:
            self.pen.polygon(xy,fill=color)
        if ink:
            if close: xy.append(xy[0])
            self.pen.line(xy,fill=ink,width=round(weight*AA),joint="curve")
            if not close:
                r=weight*AA/2
                for x,y in (xy[0],xy[-1]): self.pen.ellipse((x-r,y-r,x+r,y+r),fill=ink)

    def oval(self, side, passing, color, tilt=0):
        # One continuous ellipse per eye or marking. Eye highlights travel with its pupil.
        x,y,w,h=(1-self.turn)*np.asarray(side)+self.turn*np.asarray(passing)
        angle=np.linspace(0,2*np.pi,80)
        u,v=w*np.cos(angle),h*np.sin(angle)
        theta=(1-self.turn)*tilt
        px=x+u*np.cos(theta)-v*np.sin(theta)
        py=y+u*np.sin(theta)+v*np.cos(theta)
        self.pen.polygon([(round(a*AA),round(b*AA)) for a,b in zip(px,py)],fill=color)

    def draw(self):
        p=self.path
        # Fins grow out of the same silhouette. The tips ease into the turn after the cheek.
        p("131 88 137 52 160 11 189 15 211 13 203 31 214 35 229 39 225 49 231 58 238 72 232 78 235 84 244 98 232 111 221 116 190 108 152 104 131 88",
          "184 103 184 80 194 57 206 51 214 45 220 50 218 60 227 62 224 67 225 73 227 81 225 87 227 91 226 96 224 101 220 106 210 110 192 110 184 103",CREAM,INK,5,fin=((151,94),85))
        for side,front in [
            ("143 82 150 58 163 38 177 31","194 99 198 82 204 69 209 62"),
            ("156 84 169 57 183 48 205 42","200 101 202 86 210 72 216 68"),
            ("177 91 188 75 203 63 218 60","206 104 211 90 216 83 222 78")]:
            p(side,front,None,FOLD,3,False,fin=((151,94),85))
        # The far pectoral and the little ventral fin reach underneath the trunk.
        p("45 147 25 144 4 152 5 165 8 177 15 180 18 190 26 204 45 195 64 174 69 162 60 153 45 147",
          "155 155 141 151 123 154 122 166 124 175 130 181 137 183 147 186 159 175 169 167 174 159 166 155 155 155",CREAM,INK,5,fin=((45,151),40))
        p("43 156 32 159 23 165 18 170","151 161 141 164 134 170 131 173",None,FOLD,3,False,fin=((45,151),40))
        p("89 180 79 196 94 232 106 242 115 249 124 244 125 232 125 213 135 201 133 190 124 178 100 174 89 180",
          "196 180 191 195 195 216 202 224 205 229 211 227 214 218 214 206 216 201 215 193 212 181 203 177 196 180",CREAM,INK,4,fin=((99,184),56))
        p("97 195 98 209 106 224 115 234","200 191 198 203 200 215 205 220",None,FOLD,3,False,fin=((99,184),56))
        # One ink contour from the forehead along the spine to the tail socket and back around the belly.
        p("30 141 31 115 43 100 53 91 52 74 66 62 82 62 98 51 119 50 133 67 145 75 155 71 174 76 207 79 228 111 242 130 256 150 235 161 226 164 215 190 189 210 160 212 129 216 94 207 77 193 49 186 28 169 30 141",
          "149 154 148 138 154 123 162 113 164 95 176 83 188 82 198 74 216 75 225 81 238 82 248 94 253 105 269 119 276 140 271 156 271 172 263 187 255 194 249 210 232 219 213 219 193 221 175 215 167 200 156 190 147 175 149 154",CREAM,INK,5)
        # These markings live inside the torso contour. The flank stages behind the near cheek.
        p("104 79 135 66 156 72 177 80 205 88 223 106 233 128 236 139 232 149 222 154 209 142 209 128 197 132 182 138 174 127 168 135 157 143 154 131 137 130 119 129 105 101 104 79",
          "172 111 186 86 205 82 218 87 236 86 249 102 258 114 265 126 266 134 264 143 252 139 252 129 246 131 239 132 240 126 235 130 229 133 224 125 217 126 200 122 182 118 172 111",ORANGE)
        p("136 79 149 74 165 76 176 78 184 82 191 88 194 94 197 100 190 103 183 100 184 109 178 119 171 119 165 119 164 109 160 107 155 117 145 115 145 108 144 99 141 90 136 79",
          "217 87 226 85 236 89 240 94 245 99 246 103 246 106 246 109 242 109 239 106 240 111 237 115 234 115 231 115 231 111 229 109 227 113 224 112 223 108 223 103 221 96 217 87",PLUM)
        p("177 152 177 144 185 140 192 143 188 134 194 127 202 129 210 130 211 137 211 137 218 127 225 133 222 143 220 149 216 152 212 156 218 161 212 169 207 170 202 176 199 185 192 182 187 180 189 173 186 172 178 180 171 175 176 165 170 164 177 158 177 152",
          "229 159 229 155 233 152 236 154 235 149 238 147 241 148 244 149 244 152 244 152 247 150 249 152 248 156 248 159 245 162 243 165 245 167 242 170 240 171 236 175 234 179 231 177 228 175 230 173 228 172 225 175 223 172 226 168 223 168 229 162 229 159",PLUM)
        # Near pectoral overlaps the cheek/torso junction, anchored above its moving tips.
        p("138 176 153 175 176 185 184 204 193 223 183 226 181 231 181 244 174 254 164 254 145 252 129 232 126 212 124 194 130 181 138 176",
          "253 155 266 151 280 153 289 160 298 168 291 175 285 178 281 184 276 186 270 182 261 180 250 169 246 162 246 158 250 155 253 155",CREAM,INK,5,fin=((140,178),76))
        for s,f in [
            ("137 181 143 197 156 210 167 217","255 160 264 163 275 170 282 174"),
            ("143 181 150 190 161 198 170 202","260 157 270 159 279 163 285 165")]:
            p(s,f,None,FOLD,3,False,fin=((140,178),76))
        # The face has one outline around the jaw; the crown and belly join the spine.
        p("54 99 57 81 87 71 110 77 140 80 155 101 157 127 165 152 148 177 131 187 109 200 74 190 59 183 34 171 25 152 33 129 36 117 46 106 54 99",
          "163 123 171 96 186 91 207 92 231 91 246 104 252 124 261 147 258 170 243 183 228 195 190 197 173 184 157 176 150 159 153 144 154 136 157 128 163 123",CREAM)
        p("33 128 27 151 36 172 58 183 82 198 110 198 132 185 154 170 164 144 157 123",
          "154 140 150 156 158 174 173 184 192 197 225 197 243 183 253 174 259 157 257 144",None,INK,4,False)
        p("54 94 54 77 66 64 83 63 94 56 109 52 122 56 134 59 142 70 141 84 146 92 153 101 153 112 143 100 134 92 125 95 111 93 106 107 96 114 80 124 59 119 56 105 54 102 53 97 54 94",
          "164 116 165 102 175 90 188 88 195 80 205 77 214 81 223 79 231 84 235 88 246 91 252 100 253 113 246 108 242 106 236 109 224 114 220 122 211 124 200 127 191 122 186 118 177 113 170 110 164 116",ORANGE)
        self.oval((74,75,9,4),(187,96,7,3),"#ffd4a4",-.42)
        self.oval((61,89,3.2,4.2),(179,105,2.5,3.5),"#ffd9b4",.15)
        # Separate left and right eyes have matched widths and a shared eye line on the passing cel.
        for eye,end,light,endlight,small,endsmall,tilt in [
            ((46,119,7.8,16),(178,143,13,16),(46,113,3.0,3.4),(175,137,4.0,4.1),(42,126,1.6,2),(183,148,2.2,2.4),.49),
            ((116,133,17.7,19),(236,143,13,16),(111,126,6.7,6),(233,137,4.0,4.1),(128,141,3,3.4),(241,148,2.2,2.4),-.50)]:
            self.oval(eye,end,INK,tilt)
            self.oval(light,endlight,"#fffdf7",tilt)
            self.oval(small,endsmall,"#fffdf7",tilt)
        self.oval((37,138,4.1,5.7),(169,161,7,4.1),PINK,.44)
        self.oval((124,161,11.5,6.5),(246,161,7,4.1),PINK,-.06)
        p("61 133 66 129 73 136 83 138 82 150 79 159 70 159 63 157 59 143 61 133",
          "197 153 203 149 211 149 218 153 217 163 214 169 207 169 201 169 198 162 197 153",INK)
        p("64 142 70 138 76 142 80 144 77 154 74 157 69 156 66 155 64 148 64 142",
          "200 159 205 155 212 155 216 159 214 165 211 167 207 167 203 167 201 163 200 159","#f99398")
        return self.im.resize((416,284),Image.Resampling.LANCZOS)


def ease(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)


def curve(t, keys, values):
    """Shape-preserving cubic between the artist's pose keys."""
    values = np.asarray(values, dtype=float)
    delta = np.diff(values)/np.diff(keys)
    slopes = np.zeros(len(keys))
    for i in range(1, len(keys)-1):
        if delta[i-1]*delta[i] > 0:
            slopes[i] = 2 / (1/delta[i-1]+1/delta[i])
    i = min(max(0, np.searchsorted(keys,t)-1),len(keys)-2)
    span = keys[i+1]-keys[i]
    u = np.clip((t-keys[i])/span,0,1)
    return ((1-ease(u))*values[i] + ease(u)*values[i+1]
            + span*u*(1-u)*((1-u)*slopes[i] - u*slopes[i+1]))


def sample(tex, x, y):
    h,w = tex.shape[:2]
    x,y = np.broadcast_arrays(x,y)
    ix,iy = np.floor(x).astype(int),np.floor(y).astype(int)
    fx,fy = (x-ix)[...,None],(y-iy)[...,None]
    keep = (x>=0)&(x<=w-1)&(y>=0)&(y<=h-1)
    ix,iy = np.clip(ix,0,w-2),np.clip(iy,0,h-2)
    a = tex[iy,ix]*(1-fx) + tex[iy,ix+1]*fx
    b = tex[iy+1,ix]*(1-fx) + tex[iy+1,ix+1]*fx
    return (a*(1-fy)+b*fy)*keep[...,None]


def over(front, back):
    return front + back*(1-front[...,3:4])


def texture(im):
    t = np.asarray(im).astype(np.float32)/255
    t[...,:3] *= t[...,3:4]
    return t


def picture(t):
    a = np.clip(t[...,3:4],0,1)
    return Image.fromarray(np.uint8(255*np.clip(np.concatenate([t[...,:3]/np.maximum(a,1e-6),a],axis=2),0,1)+.5))


def polygon(tex, coords):
    mask = Image.new("L",(tex.shape[1],tex.shape[0]))
    ImageDraw.Draw(mask).polygon(coords,fill=255)
    return np.asarray(mask,dtype=np.float32)[...,None]/255



class GoldfishTurn:
    def __init__(self, original):
        self.original = original
        self.w, self.h = original.size
        self.y, self.x = np.mgrid[:self.h,:self.w]
        art = texture(original)
        # These contour coordinates follow the anatomical base of the fan.
        edge = [(243,-1),(242,78),(236,97),(229,109),(234,117),(242,128),
                (247,139),(245,148),(238,155),(227,161),(220,175),(212,189),
                (194,206),(191,266),(191,285)]
        keep = polygon(art,[(-1,-1),*edge,(-1,self.h+1)])
        tail = art*(1-keep)
        self.side_torso = art*keep
        bank = polygon(tail,[(0,-1),(417,-1),(417,137),(358,133),(349,146),
                            (336,152),(323,155),(305,151),(284,141),(261,136),(241,141),(0,141)])
        self.fans = []
        along = np.arange(-150, 260)
        across = np.arange(-150, 151)[:,None]
        for ink, degrees in [(tail*bank, -37), (tail*(1-bank), 37)]:
            angle = math.radians(degrees)
            co, si = math.cos(angle), math.sin(angle)
            slab = sample(ink, 235+along*co-across*si, 141+along*si+across*co)
            solid = slab[...,3] > .45
            valid = solid.any(axis=0)
            top = across[0,0] + np.argmax(solid,axis=0)
            bottom = across[-1,0] - np.argmax(solid[::-1],axis=0)
            mid = (top+bottom)/2
            self.fans.append((ink,co,si,along[valid],mid[valid]))

    def fan(self, index, degrees, length, breadth, root, side):
        # Rotate the entire lobe in the picture plane around the covered socket.
        # Register paint across each rib at its actual inked edges; the lobe stays
        # broad when the other side comes into view.
        ink,co,si,along,spine = self.fans[index]
        a = math.radians(degrees)
        x,y = self.x-root[0],self.y-root[1]
        u = (x*math.cos(a)+y*math.sin(a))/length
        v = (-x*math.sin(a)+y*math.cos(a))/breadth
        mid = np.interp(u,along,spine)
        distance = v - (1-2*side)*mid
        def surface(v):
            return sample(ink,235+u*co-v*si,141+u*si+v*co)
        if side == 0:
            return surface(mid+distance)
        if side == 1:
            return surface(mid-distance)
        return (1-side)*surface(mid+distance) + side*surface(mid-distance)

    def frame(self,i,count):
        if i == 0:
            return self.original
        if i == count-1:
            return self.original.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        p=i/(count-1)
        outgoing=p>.5
        half=(1-p if outgoing else p)*2
        front=curve(half,[0,.28,.53,.78,1],[0,.035,.30,.78,1])
        beats=[0,.28,.55,.80,1]
        follow=curve(half,beats,[0,.015,.24,.72,1] if not outgoing else [0,.08,.41,.86,1])
        body=texture(GoldfishCel(front,follow).draw())
        # The first anticipation drawing keeps the original side ink. Its material
        # detail resolves into the matched pencil drawing before the head moves.
        detail = 1-ease((half-.03)/.22)
        if detail > 0:
            body = (1-detail)*body + detail*self.side_torso
        if outgoing:
            body = body[:,::-1]
        # Keep the cheeks and belly readable while the flank bends into the turn.
        # The socket lies inside this drawing throughout the stroke.
        if front > 0:
            body = sample(body,207.5+(self.x-207.5)/(1+.18*front),
                          151+(self.y-151)/(1+.07*front))
        socket_x = 235-27.5*front
        root = (415-socket_x if outgoing else socket_x, 141-4*front)
        # Lead with the upper edge; the lower edge trails. Both tips travel
        # along their own arcs through the passing drawing, without swapping cels.
        beats = [0,.17,.32,.44,.52,.64,.77,.88,1]
        upper = curve(p,beats,[-37,-29,-45,-80,-115,-140,-152,-146,-143])
        lower = curve(p,beats,[37,48,40,44,58,97,132,149,143])
        length = curve(p,beats,[1,1,.85,.65,.66,.69,.85,.98,1])
        width = curve(p,beats,[1,1.02,1,.99,1.03,1.04,1,1,1])
        side = ease((p-.36)/.32)
        top = self.fan(0,upper,length,width,root,side)
        bottom = self.fan(1,lower,length,width,root,side)
        return picture(over(body,over(top,bottom)))


def render_goldfish(resources):
    art=GoldfishTurn(Image.open(resources/"F02.png").convert("RGBA"))
    count,columns,width=33,11,208
    height=round(width*art.h/art.w)
    atlas=Image.new("RGBA",(columns*width,3*height))
    for i in range(count):
        cel=art.frame(i,count).resize((width,height),Image.Resampling.LANCZOS)
        atlas.paste(cel,(i%columns*width,i//columns*height))
    atlas.save(resources/"F02-turn.png",optimize=True)
