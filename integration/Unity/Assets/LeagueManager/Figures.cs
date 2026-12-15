using UnityEngine;

namespace LeagueManager
{
    // Segmented, original heraldic figures. All motion is a pure function of
    // the playback clock so a scrub or a second viewing gives the same pose.
    public sealed partial class ReplayStage
    {
        readonly Transform[] bodies=new Transform[10];
        readonly Transform[,] limbs=new Transform[10,2];
        readonly Transform[] wings=new Transform[2];
        readonly Transform[] coils=new Transform[8];
        readonly float[] powers=new float[10];
        Transform wyrm, leviathan;
        Transform Gem(Transform root,Vector3 at,Vector3 scale,Color color,float tilt=0)
        {
            var t=Shape(root,PrimitiveType.Cube,at,scale,color);
            t.localRotation=Quaternion.Euler(0,45,tilt);
            return t;
        }

        void BuildFigure(int id)
        {
            var root=pieces[id]=Group(transform,"Player "+id);
            int role=id%5;
            Color team=Side(id/5), metal=C(0xb69b77), dark=C(0x252635);
            var body=bodies[id]=Group(root,"Mantle");
            body.localPosition=V(0,.82f,0);
            float width=role==0 ? .86f:role==4 ? .54f:.64f;
            Shape(root,PrimitiveType.Cylinder,V(0,.085f,0),V(.92f,.066f,.92f),team);
            Shape(root,PrimitiveType.Cylinder,V(0,.15f,0),V(.81f,.05f,.81f),dark);
            Gem(body,V(0,-.04f,0),V(width*.72f,.66f,width*.72f),dark);
            Gem(body,V(0,.27f,0),V(width*.69f,.2f,width*.69f),team);
            Shape(body,PrimitiveType.Sphere,V(0,.54f,0),V(.47f,.54f,.47f),metal);
            Shape(body,PrimitiveType.Cube,V(0,.53f,.18f),V(.4f,.13f,.095f),dark);
            Shape(body,PrimitiveType.Cube,V(0,.54f,.24f),V(.24f,.05f,.02f),team);
            for(int j=0;j<2;j++)
            {
                float side=j==0?-1:1;
                Gem(body,V(side*width*.55f,.18f,0),Vector3.one*(role==0 ? .42f:.27f),metal,20*side);
                var leg=limbs[id,j]=Group(root,"Greave");
                leg.localPosition=V(side*.16f,.61f,0);
                Shape(leg,PrimitiveType.Cube,V(0,-.21f,.015f),V(.21f,.42f,.26f),dark);
                Shape(body,PrimitiveType.Capsule,V(side*width*.55f,-.085f,.12f),V(.18f,.24f,.19f),team);
                if(role==1 || role==4)
                    Gem(body,V(side*.24f,role==1 ? .8f:.53f,-.08f),V(.13f,role==1 ? .45f:.32f,.11f),team,-side*24);
            }
            if(role==2) Gem(body,V(0,1.04f,0),Vector3.one*.27f,team,45);
            if(role==3) Shape(body,PrimitiveType.Cube,V(0,.86f,-.09f),V(.13f,.28f,.42f),team);
            if(role==4) Shape(body,PrimitiveType.Cylinder,V(0,.92f,0),V(.46f,.028f,.46f),metal);
        }

        void Guardians()
        {
            var root=pieces[10]=Group(transform,"River guardians");
            wyrm=Group(root,"Cinder drake");
            leviathan=Group(root,"Abyss guardian");
            var bronze=C(0xc78643);
            var scales=C(0x6d2d2c);
            var violet=C(0x584785);
            Shape(wyrm,PrimitiveType.Sphere,V(0,1.18f,0),V(1.35f,1.58f,1.98f),scales);
            Shape(wyrm,PrimitiveType.Capsule,V(0,1.5f,-.56f),V(.75f,.63f,.78f),bronze).localRotation=Quaternion.Euler(-28,0,0);
            Gem(wyrm,V(0,1.96f,-.88f),V(.78f,.61f,.75f),scales);
            Shape(wyrm,PrimitiveType.Cube,V(0,1.82f,-1.34f),V(.53f,.35f,.48f),bronze);
            for(int j=0;j<2;j++)
            {
                float side=j==0?-1:1;
                Gem(wyrm,V(.29f*side,2.4f,-.74f),V(.16f,.72f,.17f),bronze,-side*27);
                Gem(wyrm,V(.23f*side,2.03f,-1.22f),Vector3.one*.14f,C(0xffed81));
                var wing=wings[j]=Group(wyrm,"Wing");
                wing.localPosition=V(.45f*side,1.46f,.19f);
                for(int n=0;n<5;n++)
                {
                    float length=1.97f-.21f*n;
                    var fan=Shape(wing,PrimitiveType.Cube,V(length*.5f*side,0,n*.29f-.3f),
                        V(length,.1f,.32f),n==0?bronze:scales);
                    fan.localRotation=Quaternion.Euler(-8,n*side*3,0);
                }
            }
            for(int n=0;n<6;n++)
                Shape(wyrm,PrimitiveType.Sphere,V(.3f*Mathf.Sin(n*.95f),.86f-.09f*n,.83f+.35f*n),
                    Vector3.one*(.72f-n*.095f),n%2==0?scales:bronze);
            Shape(leviathan,PrimitiveType.Sphere,V(0,1.05f,0),V(1.56f,2.32f,1.56f),violet);
            Gem(leviathan,V(0,1.8f,-.57f),V(.86f,.86f,.47f),C(0x28213f),45);
            Gem(leviathan,V(0,1.8f,-.94f),V(.27f,.46f,.27f),C(0xead8ff));
            for(int n=0;n<coils.Length;n++)
            {
                var joint=coils[n]=Group(leviathan,"Tendril");
                joint.localPosition=Quaternion.Euler(0,n*45,0)*V(0,.28f,.54f);
                for(int k=0;k<5;k++)
                    Shape(joint,PrimitiveType.Sphere,V(0,.1f*k*k,.37f*k-.03f*k*k),Vector3.one*(.54f-k*.06f),
                        k==4?C(0xc98bff):violet);
            }
        }

        void Pose(Snapshot f,float clock,float progress)
        {
            System.Array.Clear(powers,0,powers.Length);
            if(f.IsFight) foreach(var cast in f.casts)
            {
                float t=(clock-cast.hit)/cast.duration;
                if(cast.src<10 && t>=-1 && t<=.22f)
                    powers[cast.src]=Mathf.Sin((t+1)*Mathf.PI/1.22f);
            }
            for(int i=0;i<10;i++)
            {
                float cycle=(f.time/60f+progress)*Mathf.PI*4+i;
                float side=i<5?1:-1;
                var t=pieces[i];
                float yaw=f.IsFight?side*90 : (side>0?45:-135);
                t.localRotation=Quaternion.Euler(0,yaw,0);
                float stride=f.IsFight?0:Mathf.Sin(cycle)*21;
                for(int n=0;n<2;n++) limbs[i,n].localRotation=Quaternion.Euler(n==0?stride:-stride,0,0);
                bodies[i].localPosition=V(0,.82f+.038f*Mathf.Cos(cycle*2)+.18f*powers[i],.24f*powers[i]);
                bodies[i].localRotation=Quaternion.Euler(14*powers[i],0,0);
            }
            if(!f.IsObjective) return;
            bool dragon=f.encounter=="dragon";
            wyrm.gameObject.SetActive(dragon);
            leviathan.gameObject.SetActive(!dragon);
            if(dragon)
            {
                wyrm.localPosition=V(0,.09f*Mathf.Sin(clock*4),0);
                wyrm.localRotation=Quaternion.Euler(3*Mathf.Cos(clock*4),16*Mathf.Sin(clock*1.6f),0);
                for(int i=0;i<2;i++)
                    wings[i].localRotation=Quaternion.Euler(0,0,(i==0?-1:1)*(17+29*Mathf.Cos(clock*4)));
            }
            else for(int i=0;i<coils.Length;i++)
                coils[i].localRotation=Quaternion.Euler(13*Mathf.Sin(clock*3+i),45*i,9*Mathf.Sin(clock*2+i));
        }
    }
}
