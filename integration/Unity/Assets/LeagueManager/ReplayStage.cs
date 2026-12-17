using UnityEngine;
using System.Linq;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    public sealed class ReplayStage : MonoBehaviour
    {
        public enum View { Director, Wide, Orbit, Follow }
        public View Mode { get; private set; }
        public bool Following => Mode==View.Follow;
        public int Selected { get; private set; }=-1;
        public void Focus(int which) { Selected=Clamp(which,0,9);Mode=View.Follow; }
        public Camera Lens { get; private set; }
        public bool Bloom { get => cinema.bloom; set => cinema.bloom=value; }
        public int ArtCount => art.Count;
        WorldArt art;
        Elemental fx;
        Cinema cinema;
        Lowlands valley;
        Transform court;
        Renderer floor, precinct;
        Figure dragon, abyss;
        readonly Figure[] actors=new Figure[11];
        readonly int[] health=new int[11], aim=new int[11];
        readonly float[] ready=new float[11], thrust=new float[11], pain=new float[11], collapse=new float[11];
        readonly float[] advance=new float[11];
        readonly Vector3[] places=new Vector3[11], home=new Vector3[11];
        static readonly float[] depth={-1.11f,1.34f,3.04f,-3.18f,-.89f};
        static readonly float[] width={2.19f,3.22f,4.52f,3.96f,5.48f};
        static readonly Vector3 Y=Vector3.up;
        static readonly Color bronze=new Color(1,.681f,.35f);
        Snapshot current;
        float azimuth, elevation, distance, manualYaw, manualPitch, manualRange;
        bool orbitArena;
        Vector3 subject;
        public static Color Side(int s) => s==0 ? new Color(.163f,.813f,1) : new Color(1,.333f,.257f);
        public int Health(int i) => health[i];
        public float Fraction(int i) => current.IsFight ? (float)health[i]/current.hp[i] : 1;
        public Vector3 LabelAt(int i) => Lens.WorldToScreenPoint(actors[i].Crown);
        public Vector3 HitAt(int i) => Lens.WorldToScreenPoint(actors[i].Target);
        public Vector3 FieldPosition(int i) => actors[i].root.localPosition;
        public Vector3 TowerPosition(int i) => valley.TowerPosition(i);

        public void Prepare(MatchPacket match)
        {
            if(art!=null)return;
            art=new WorldArt();
            var view=WorldArt.Node("Broadcast",transform).gameObject;
            Lens=view.AddComponent<Camera>();
            Lens.nearClipPlane=.145f;Lens.farClipPlane=125f;
            Lens.backgroundColor=new Color(.039f,.071f,.12f);
            Lens.clearFlags=CameraClearFlags.SolidColor;
            Lens.allowHDR=false; Lens.allowMSAA=true;
            cinema=view.AddComponent<Cinema>();
            cinema.lens=art.Surface("Lens");
            if(Application.isPlaying) view.AddComponent<AudioListener>();
            fx=new Elemental(art,transform);
            court=WorldArt.Node("The Crown",transform);
            floor=art.Place("floor",court,Vector3.zero,bronze,bronze).GetComponent<Renderer>();
            precinct=art.Place("sanctum",court,Vector3.zero,bronze,bronze).GetComponent<Renderer>();
            var fire=Elemental.Hue("fire");var night=Elemental.Hue("void");
            dragon=new Figure(art,court,"dragon",10,fire,fire);
            abyss=new Figure(art,court,"abyss",10,night,night);
            var catalog=JsonUtility.FromJson<LeagueSeed>(Resources.Load<TextAsset>("NativeLeague").text);
            int[] variant=new int[5];
            for(int i=0;i<10;i++)
            {
                var player=match.frames[0].players[i];
                int hash=17;
                foreach(var ch in player.champion??"")hash=unchecked(hash*31+ch);
                int role=i%5;
                if(i<5)variant[role]=hash&1;
                int id=role+5*(i<5?variant[role]:1-variant[role]);
                Color element=bronze;
                bool found=false;
                foreach(var f in match.frames)
                {
                    if(!f.IsFight)continue;
                    foreach(var c in f.casts)
                    {
                        if(c.src!=i || c.fx=="smite")continue;
                        element=Elemental.Hue(c.fx); found=true; break;
                    }
                    if(found)break;
                }
                actors[i]=new Figure(art,transform,"herald"+id,i,Side(i/5),element);
                int style=catalog.champions.FirstOrDefault(c=>c.role==role&&c.name==player.champion)?.style??1;
                actors[i].Equip(art,player.champion,style,Side(i/5),element);
            }
            valley=new Lowlands(art,transform,actors);
        }

        public void ToggleView() { Selected=-1;Mode=Mode==View.Director?View.Wide:View.Director; }
        public void Orbit(float dx,float dy,float zoom)
        {
            if(Mode!=View.Orbit)
            {
                manualYaw=azimuth;manualPitch=elevation;manualRange=distance;
                Selected=-1; Mode=View.Orbit; orbitArena=current.IsFight;
            }
            manualYaw+=dx;manualPitch=Clamp(manualPitch+dy,orbitArena?9:33,81);
            manualRange=Clamp(manualRange*zoom,orbitArena?5.4f:11,orbitArena?24:67);
        }
        void FrameCamera(Vector3 target,float yaw,float pitch,float range,float field,float shake)
        {
            subject=target;azimuth=yaw;elevation=pitch;distance=range;
            if(Mode==View.Orbit){azimuth=manualYaw;elevation=manualPitch;distance=manualRange;}
            if(Following)
            {
                var player=actors[Selected];
                subject=player.root.position+Y*1.13f;
                // Aim from the flank, close enough to read the face but clear of the casting arm.
                float angle=Selected<5?-1:1;
                azimuth=current.IsFight?angle*32:angle*28;
                elevation=current.IsFight?15:36;
                distance=current.IsFight?5.7f:7.7f;
                field=38;
            }
            var rot=Quaternion.Euler(elevation,azimuth,0);
            float aspect=Max(1.05f,Lens.aspect);
            Lens.fieldOfView=2*Rad2Deg*Atan(Tan(field*Deg2Rad*.5f)*Max(1,1.68f/aspect));
            var pos=subject-rot*Vector3.forward*distance+rot*Vector3.up*shake;
            Lens.transform.SetPositionAndRotation(pos,rot);
        }
        void ComposeField(Snapshot f,Vector3 target,float p,float t)
        {
            float track=0;
            if(Mode!=View.Wide && f.time>0)
            {
                track=SmoothStep(0,1,p*4.53f)*SmoothStep(0,1,(1-p)*4.84f);
                if(f.kind=="farm" && f.time%180!=0)track=0;
                if(f.kind=="nexus")track=SmoothStep(0,1,p*2.85f);
            }
            float approach=f.kind=="kill"||f.kind=="nexus"?12.4f:16.5f;
            float angle=target.z>12?-155:target.x>13?67:target.x< -13?-67:-26;
            float wide=Mode==View.Wide?56:54;
            Vector3 center=new Vector3(0,0,-3.7f);
            FrameCamera(Vector3.Lerp(center,target,track),
                Lerp(0,angle+10*Sin(t*.69f),track),Lerp(58,38,track),Lerp(wide,approach,track),
                Lerp(50,42,track),0);
        }

        void ReadEncounter(Snapshot f,float clock)
        {
            for(int i=0;i<11;i++)
            {
                health[i]=f.hp[i];
                aim[i]=f.IsObjective?10:(i+5)%10;
                ready[i]=thrust[i]=pain[i]=collapse[i]=advance[i]=0;
            }
            aim[10]=0;
            foreach(var c in f.casts)
            {
                float age=clock-c.hit, phase=1+age/c.duration;
                if(age>=0)
                {
                    health[c.dst]=c.after;
                    if(c.amount>0) pain[c.dst]=Max(pain[c.dst],Max(0,1-age/.34f));
                    if(c.ko || c.after==0) collapse[c.dst]=Clamp01(age/.801f);
                }
                if(phase<-.45f || age>.456f)continue;
                int who=c.src;
                if(c.dst!=who && c.amount>=0)aim[who]=c.dst;
                ready[who]=Max(ready[who],Max(0,1-Abs(phase-.184f)*3.81f));
                thrust[who]=Max(thrust[who],Max(0,1-Abs(phase-.537f)*2.12f));
                float amount=c.fx=="cut"||c.fx=="wind"?1.94f:who%5<2?1.09f:.56f;
                advance[who]=Max(advance[who],amount*SmoothStep(0,1,(phase-.08f)*2.04f)*SmoothStep(0,1,1-age*2.48f));
            }
        }

        void Arrange(Snapshot f,float clock,float t)
        {
            bool neutral=f.IsObjective;
            home[10]=places[10]=new Vector3(0,0,.487f);
            for (int i=0;i<10;i++)
            {
                float sign=i<5?-1:1;
                int r=i%5;
                float inward=neutral?0:.82f;
                float spread=neutral?(r==0 ? .64f:r==1 ? .68f:r==2 ? .4f:0):0;
                float x=(width[r]+spread-inward+1.06f*(1-SmoothStep(0,1,clock*1.193f)))*sign;
                float z=depth[r]+.54f*sign*Sin(.91f*t+i*2.73f);
                home[i]=new Vector3(x+.324f*Cos(1.81f*t+i),0,z);
            }
            for(int i=0;i<10;i++)
            {
                var ray=home[aim[i]]-home[i];
                float reach=Min(Max(0,ray.magnitude-(aim[i]==10?2.16f:1.04f)),advance[i]);
                places[i]=home[i]+ray.normalized*(reach-.212f*pain[i]);
            }
            // Keep the five role silhouettes readable when two attacks cross.
            for(int i=0;i<10;i++) for(int j=0;j<i;j++)
            {
                var delta=places[i]-places[j];
                if(delta.sqrMagnitude<1.38f)
                {
                    Vector3 correction=delta.normalized*((1.18f-delta.magnitude)*.5f);
                    places[i]+=correction;places[j]-=correction;
                }
            }
            for(int i=0;i<10;i++)
            {
                float run=Clamp01(.242f+advance[i]+Max(0,.923f-clock));
                Vector3 look=places[aim[i]]-Vector3.forward*.71f;
                actors[i].Act(places[i],look,t,run,ready[i],thrust[i],pain[i],collapse[i],1);
            }
            if(neutral)
            {
                float yaw=180+16*Sin(t*1.18f)-Sign(places[aim[10]].x)*23*(ready[10]+thrust[10]);
                actors[10].Roar(places[10],yaw,t,ready[10],thrust[10],pain[10],collapse[10],.94f);
            }
        }

        void Direct(Snapshot f,float clock)
        {
            float ratio=clock/f.seconds;
            Spell last=f.casts[f.casts.Length-1];
            float impact=clock-last.hit;
            bool wide=Mode==View.Wide;
            float close=wide?0:SmoothStep(0,1,(impact+1.23f)*1.46f)*SmoothStep(0,1,(1.8f-impact)*.97f);
            float intro=1-SmoothStep(0,1,clock*.82f);
            Vector3 center=Y*(f.IsObjective?1.49f:1.12f);
            Vector3 focus=Vector3.Lerp(actors[last.src].Target,actors[last.dst].Target,.628f);
            float sign=last.src<5?-1:1;
            var target=Vector3.Lerp(center,focus,close*.79f);
            float yaw=wide?0:Sin(ratio*4.82f-.93f)*13+sign*(18*intro+24*close);
            float pitch=wide?35:22.3f+3*Sin(ratio*6.28f)-9*intro-9.57f*close;
            float range=wide?18.9f:(f.IsObjective?16.26f:15.66f)-1.6f*intro-4.9f*close;
            float kick=wide?0:Sin(impact*27)*.11f*Clamp01(1-Abs(impact)*2.1f);
            FrameCamera(target,yaw,pitch,range,40,kick);
        }
        void BattleLights(Snapshot f,float clock,float t)
        {
            fx.Air(104,8.925f);
            var rune=f.encounter=="baron"?Elemental.Hue("void"):f.IsObjective?Elemental.Hue("fire"):bronze;
            for(int j=0;j<18;j++)
            {
                float angle=j*PI/9;
                Vector3 spot=new Vector3(Sin(angle)*8.011f,1.006f,Cos(angle)*8.011f);
                if(Vector3.Dot(spot,Lens.transform.forward)>-4.7f)fx.Torch(spot,j%2==0?bronze:rune,.832f,j);
            }
            for(int k=0;k<3;k++)
                fx.Arc(Y*.062f,3.3f,.032f,t*.327f+k*2.0944f,1.65f,rune,.72f,28);
            for(int i=0;i<10;i++)
                fx.Marker(actors[i].root.position,.596f,Side(i/5),health[i]>0 ? .695f:.12f);
            if(f.IsObjective)
            {
                fx.Shadow(places[10],2.766f);
                fx.Glow(actors[10].Source,.883f,rune,.271f+ready[10]*.51f);
            }
            for(int i=0;i<f.casts.Length;i++)
            {
                var c=f.casts[i];
                if(clock<c.hit-c.duration || clock>c.hit+1.33f) continue;
                fx.Cast(c,actors[c.src].Source,actors[c.dst].Target,clock,i);
            }
        }

        public void Draw(Snapshot f,Snapshot previous,float clock,float progress)
        {
            if(current!=f)
            {
                current=f;
                if(Mode==View.Orbit && f.IsFight!=orbitArena)Mode=View.Director;
                court.gameObject.SetActive(f.IsFight);valley.root.gameObject.SetActive(!f.IsFight);
                dragon.root.gameObject.SetActive(f.encounter=="dragon");
                abyss.root.gameObject.SetActive(f.encounter=="baron");
                actors[10]=f.encounter=="baron"?abyss:dragon;
                if(f.IsFight)
                {
                    Color tint=f.encounter=="baron"?Elemental.Hue("void"):f.IsObjective?Elemental.Hue("fire"):bronze;
                    art.Tint(floor,bronze,tint);art.Tint(precinct,bronze,tint);
                }
            }
            if(f.IsFight)
            {
                float t=f.time*.082f+clock;
                ReadEncounter(f,clock); Arrange(f,clock,t); Direct(f,clock);
                fx.Begin(Lens.transform,t,true);
                BattleLights(f,clock,t);
            }
            else
            {
                float t=(f.time/60f+progress)*5.3f;
                var target=valley.Compose(f,previous,progress,t);
                ComposeField(f,target,progress,t);
                fx.Begin(Lens.transform,t,false);
                valley.Illuminate(fx,f,previous,progress,t);
            }
            fx.End();
        }
        void OnDestroy() { art?.Dispose();art=null; }
        public void ReleaseArt() { art?.Dispose();art=null; }
    }
}
