using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    internal sealed class Lowlands
    {
        public readonly Transform root;
        readonly Transform[] keeps=new Transform[2], towers=new Transform[18], wave=new Transform[36];
        readonly Figure[] heroes;
        readonly Figure[] monsters=new Figure[2];
        readonly Vector3[] bases=new Vector3[2], pits=new Vector3[2], front=new Vector3[6];
        readonly Vector3[] targets=new Vector3[18];
        readonly float[] lines=new float[3];
        readonly float[] distance={.356f,.256f,.145f};
        static readonly Vector3 Y=Vector3.up;
        static Vector3 Point(float x,float z) => new Vector3(x,0,z);
        static readonly Vector3[] road={Point(-16,-16),Point(-18,-12),Point(-18,10),Point(-17,14),
                                       Point(-14,17),Point(-10,18),Point(12,18),Point(16,16)};
        static Vector3 Along(int lane,float u)
        {
            u=Clamp01(u);
            Vector3 p;
            if(lane==1) p=Vector3.Lerp(road[0],road[7],u);
            else
            {
                float remaining=u*65.433f;
                p=road[7];
                for(int j=1;j<road.Length;j++)
                {
                    float d=Vector3.Distance(road[j-1],road[j]);
                    if(remaining<=d) {p=Vector3.Lerp(road[j-1],road[j],remaining/d);break;}
                    remaining-=d;
                }
                if(lane==2) p=Point(p.z,p.x);
            }
            float river=Abs(p.x+p.z-1.238f*Sin(.342f*p.x));
            p.y=Max(0,.307f-.062f*river);
            if(u<.085f||u>.915f)p.y=Max(.235f,p.y);
            return p;
        }
        static Vector3 Across(int l,float u)=> Vector3.Cross(Y,(Along(l,u+.01f)-Along(l,u-.01f))).normalized;
        public Lowlands(WorldArt art,Transform parent,Figure[] figures)
        {
            root=WorldArt.Node("Lowlands",parent);
            heroes=figures;
            art.Place("valley",root,Vector3.zero,Color.white,Color.white);
            art.Place("forest",root,Vector3.zero,Color.white,Color.white);
            for (int s=0;s<2;s++)
            {
                int sign=s==0?-1:1;
                Color team=ReplayStage.Side(s);
                bases[s]=Point(sign*16,sign*16)+Y*.234f;
                keeps[s]=art.Place("sanctuary",root,bases[s],team,team);
                pits[s]=Point(-7.433f*sign,7.433f*sign)+Y*.21f;
                var element=Elemental.Hue(s==0?"fire":"void");
                monsters[s]=new Figure(art,root,s==0?"dragon":"abyss",10,element,element);
                for (int l=0;l<3;l++)
                {
                    for(int j=0;j<3;j++)
                    {
                        int k=s*9+l*3+j;
                        float u=s==0?distance[j]:1-distance[j];
                        targets[k]=Along(l,u)+Across(l,u)*(sign*.93f);
                        towers[k]=art.Place("tower",root,targets[k],team,team);
                    }
                    for(int j=0;j<6;j++)
                        wave[18*s+6*l+j]=art.Place("wisp",root,Vector3.zero,team,team);
                }
            }
        }

        public Vector3 TowerPosition(int slot)=>targets[slot];

        public Vector3 Compose(Snapshot frame,Snapshot old,float phase,float t)
        {
            for(int l=0;l<3;l++)
            {
                float push=Lerp(old.pressure[l],frame.pressure[l],SmoothStep(0,1,phase));
                float line=.5f+.269f*push;
                if(frame.kind=="tower" && l==frame.lane)
                {
                    int tower=Clamp(frame.laneTowers[frame.side*3+l]-1,0,2);
                    line=Lerp(line,frame.side==0?1-distance[tower]:distance[tower],SmoothStep(0,1,phase*1.7f));
                }
                lines[l]=line;
            }
            for(int s=0;s<2;s++)
            {
                int dir=s==0?1:-1;
                bool won=frame.kind=="nexus" && frame.side==s;
                bool fallen=frame.kind=="nexus" && frame.side!=s;
                keeps[s].localPosition=bases[s]-Y*(fallen?4.7f*SmoothStep(0,1,(phase-.58f)*3.3f):0);
                float since=frame.time/60;
                bool captured=(s==0?frame.dragons[0]+frame.dragons[1]:frame.barons[0]+frame.barons[1])>
                              (s==0?old.dragons[0]+old.dragons[1]:old.barons[0]+old.barons[1]);
                bool alive=since>=(s==0?4:20) && !captured;
                monsters[s].root.gameObject.SetActive(alive);
                if(alive) monsters[s].Roar(pits[s],161+17*Sin(t*.82f),t,0,0,0,0,s==0 ? .46f:.51f);
                for(int l=0;l<3;l++)
                {
                    float pos=lines[l]-dir*.023f;
                    front[s*3+l]=Along(l,pos);
                    for(int j=0;j<3;j++)
                    {
                        int k=s*9+l*3+j;
                        int index=(1-s)*3+l;
                        float down=old.laneTowers[index]>j ? 1 :
                            frame.laneTowers[index]>j ? SmoothStep(0,1,(phase-.59f)*3.42f) : 0;
                        towers[k].gameObject.SetActive(down<1);
                        towers[k].localPosition=targets[k]-Y*(3.92f*down);
                        towers[k].localRotation=Quaternion.Euler(0,0,dir*21*down);
                    }
                    for(int j=0;j<6;j++)
                    {
                        float arrival=Repeat(t*.131f+j*.14f+.13f*l,1);
                        float roadPos=Lerp(s,pos,Min(1,arrival*1.7f))-dir*(j%3)*.011f;
                        var obj=wave[s*18+l*6+j];
                        var a=Along(l,roadPos);
                        obj.localPosition=a+Across(l,roadPos)*(.39f*((j%3)-1)+.19f*dir)+Y*(.089f+.087f*Sin(7*t+j));
                        var face=Along(l,roadPos+.021f*dir)-a;
                        if(face.sqrMagnitude>.0001f) obj.localRotation=Quaternion.LookRotation(face);
                    }
                }
                for(int role=0;role<5;role++)
                {
                    int i=s*5+role;
                    int l=role==0?0:role<3?1:2;
                    if(role==1 && frame.kind=="gank") l=Clamp(frame.lane,0,2);
                    float depart=frame.time==0?SmoothStep(0,1,phase):1;
                    float laneProgress=lines[l]-dir*((role==3 ? .084f:role==4 ? .064f:.052f)+.012f*Sin(t*2.7f+i));
                    float u=Lerp(s==0 ? .062f:.938f,laneProgress,depart);
                    float lateral=role==1?-1.27f:role==3 ? .64f:role==4?-.68f:.2f;
                    var point=Along(l,u)+Across(l,u)*(lateral+.153f*Cos(t*2.18f+i));
                    var focus=front[(1-s)*3+l];
                    if(frame.time==0) point+=Across(l,u)*(.73f*(role-2)*(1-depart));
                    if(role==1 && frame.time>0)
                    {
                        var roam=Vector3.Lerp(pits[0],pits[1],.5f+.42f*Sin(t*.407f));
                        float enter=frame.kind=="gank"?SmoothStep(0,1,phase*1.6f):0;
                        point=Vector3.Lerp(roam,point,enter);
                        point.y=Max(.21f,point.y);
                    }
                    if(won || fallen)
                    {
                        var target=bases[1-frame.side];
                        float yaw=(role-2)*.53f+(frame.side==0?3.92f:.79f);
                        point=Vector3.Lerp(point,target+Point(Sin(yaw),Cos(yaw))*(won?4.55f:2.52f),SmoothStep(0,1,phase*1.5f));
                        focus=target;
                    }
                    float cycle=Repeat(t*.64f+i*.71f,1);
                    float leap=Max(0,1-7*Abs(cycle-.58f));
                    float load=Max(0,1-6*Abs(cycle-.39f));
                    float death=frame.players[i].deaths>old.players[i].deaths ? Clamp01((phase-.64f)*4.5f):0;
                    heroes[i].Act(point,focus,t,depart<1||role==1 ? .94f:.44f,load,leap,0,death,1.05f);
                }
            }
            if(frame.kind=="nexus")return bases[1-frame.side]+Y;
            int lane=Clamp(frame.lane,0,2);
            return Along(lane,lines[lane])+Y*.78f;
        }

        public void Illuminate(Elemental fx,Snapshot f,Snapshot previous,float phase,float t)
        {
            fx.Air(87,23);
            for(int s=0;s<2;s++)
            {
                var team=ReplayStage.Side(s);
                var core=keeps[s].position+Y*2.37f;
                fx.Glow(core,2.1f,team,.713f);
                if(f.kind=="nexus" && f.side==1-s)
                    fx.Burst(bases[s]+Y*2,Elemental.Hue("sun"),(phase-.61f)*3,111,2.03f,56);
                if(monsters[s].root.gameObject.activeSelf)
                    fx.Arc(pits[s],1.96f,.06f,t,5.4f,Elemental.Hue(s==0?"fire":"void"),.83f);
                for(int l=0;l<3;l++)
                {
                    var toward=front[(1-s)*3+l];
                    for(int j=0;j<3;j++)
                    {
                        int k=s*9+l*3+j;
                        int index=(1-s)*3+l;
                        if(f.laneTowers[index]>j && previous.laneTowers[index]<=j)
                            fx.Burst(targets[k]+Y*1.45f,Elemental.Hue("fire"),(phase-.605f)*3.72f,k,1.68f,32);
                        if(!towers[k].gameObject.activeSelf)continue;
                        var source=towers[k].position+Y*2.89f;
                        fx.Shadow(targets[k],1.705f);fx.Glow(source,1.18f,team,.62f+.14f*Sin(t*3+k));
                        if((toward-source).sqrMagnitude<77)
                        {
                            float u=Repeat(.914f*t+k*.718f,1);
                            var aim=Vector3.Lerp(source,toward+Y*.53f,u);
                            fx.Trail(Vector3.Lerp(source,toward+Y*.53f,u-.22f),aim,.007f,.085f,team,.16f,.92f);
                            fx.Glow(aim,.39f,team);
                        }
                    }
                    float q=Repeat(t*1.81f+l+.43f*s,1);
                    var p=Vector3.Lerp(front[s*3+l],toward,q)+Y*(.718f+.358f*Sin(PI*q));
                    fx.Glow(p,.258f,team);fx.Glow(p,.108f,Color.white);
                }
                for(int j=0;j<5;j++)
                {
                    var hero=heroes[5*s+j];
                    fx.Marker(hero.root.position,.91f,team,.94f);
                    fx.Glow(hero.Crown,.26f,team,.96f);
                }
            }
        }
    }
}
