using System.Collections.Generic;
using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    // Local joint poses are evaluated from match time. Slow motion, scrubbing and
    // reverse seeks always reach the same silhouette and the same contact point.
    internal sealed class Figure
    {
        public readonly Transform root;
        readonly Dictionary<string,Transform> joints=new Dictionary<string,Transform>();
        readonly Transform[] arms=new Transform[2], forearms=new Transform[2],
                             legs=new Transform[4], feet=new Transform[2], wings=new Transform[2];
        readonly Transform[] tail=new Transform[7], tendrils=new Transform[24];
        readonly Transform hips, chest, head, cape, sigil, body, neck, jaw;
        readonly bool beast, drake;
        readonly int slot;
        readonly float build;
        public Vector3 Target => beast ? head.position : chest.position;
        public Vector3 Source => drake ? jaw.TransformPoint(0,.01f,.85f) :
            beast ? head.TransformPoint(0,0,.98f) : forearms[1].TransformPoint(0,-.303f,.084f);
        public Vector3 Crown => head.position+Vector3.up*(slot%5==2 ? .96f:.81f);

        public Figure(WorldArt art,Transform parent,string model,int index,Color team,Color element)
        {
            root=art.Place(model,parent,Vector3.zero,team,element,joints);
            slot=index;
            beast=slot==10;
            drake=model=="dragon";
            head=joints["head"];
            if (beast)
            {
                body=joints["body"];
                if (drake)
                {
                    neck=joints["neck"]; jaw=joints["jaw"];
                    for(int i=0;i<2;i++) wings[i]=joints["wing"+i];
                    for(int i=0;i<4;i++) legs[i]=joints["leg"+i];
                    for(int i=0;i<7;i++) tail[i]=joints["tail"+i];
                }
                else for(int i=0;i<24;i++) tendrils[i]=joints["arm"+i/3+"_"+i%3];
                return;
            }
            build=index%5==0?1.12f:index%5==3 ? .94f:index%5==4 ? .96f:1;
            hips=joints["hips"]; chest=joints["chest"]; cape=joints["cape"]; sigil=joints["sigil"];
            for(int i=0;i<2;i++) {
                arms[i]=joints["arm"+i]; forearms[i]=joints["hand"+i];
                legs[i]=joints["thigh"+i]; feet[i]=joints["shin"+i];
            }
        }

        public void Equip(WorldArt art,string champion,int style,Color team,Color element)
        {
            if(!beast)NativeRelics.Equip(art,forearms[1],forearms[0],head,champion,style,team,element);
        }
        public void Act(Vector3 spot,Vector3 toward,float t,float run,float windup,float strike,
                        float hurt,float fall,float size)
        {
            var facing=toward-spot; facing.y=0;
            if(facing.sqrMagnitude<.0001f) facing=Vector3.forward;
            float wave=Sin(t*2.83f+slot*1.72f);
            float gait=Sin(t*8.9f+slot)*run;
            float step=Abs(gait);
            float death=SmoothStep(0,1,fall);
            root.localPosition=spot+Vector3.up*(.08f*step-.06f*windup+.089f*strike+.205f*death);
            root.localScale=Vector3.one*(build*size);
            root.localRotation=Quaternion.LookRotation(facing)*Quaternion.Euler(-87*death,0,9*death);
            hips.localRotation=Quaternion.Euler(8*run+4*windup,9*gait,3*gait);
            chest.localRotation=Quaternion.Euler(4+wave*2.83f-14*windup+27*strike-26*hurt,
                                            -12+32*windup-28*strike-14*gait,7*hurt-5*strike);
            head.localRotation=Quaternion.Euler(-3*wave+6*strike-12*hurt-14*run,12-28*windup+19*strike+7*gait,4*wave);
            cape.localRotation=Quaternion.Euler(10+5*Sin(t*3.71f+slot)+27*run+23*strike,9*wave,5*gait);
            sigil.localRotation=Quaternion.Euler(0,0,21*Sin(t*.97f+slot)+strike*37);
            for (int i=0;i<2;i++)
            {
                float side=i==0?-1:1, swing=side*gait;
                legs[i].localRotation=Quaternion.Euler(-13-35*swing+side*(11+windup*19+strike*16)+18*death,side*11,side*6);
                feet[i].localRotation=Quaternion.Euler(16+Max(0,-swing)*37+windup*16+death*14,0,0);
                float forward=i==1 ? -109*strike+31*windup : -37*strike-47*windup;
                arms[i].localRotation=Quaternion.Euler(5+35*swing+forward+3*wave-22*hurt,side*(12+13*windup),
                                                     side*(11+19*windup+14*hurt+27*death));
                forearms[i].localRotation=Quaternion.Euler(-25-25*run-56*windup-8*wave+23*strike,0,0);
            }
        }

        public void Roar(Vector3 spot,float yaw,float t,float charge,float snap,float pain,float fall,float size)
        {
            float pulse=Sin(t*2.61f), f=SmoothStep(0,1,fall);
            root.localPosition=spot-Vector3.up*f*(drake ? .79f:2.68f);
            root.localRotation=Quaternion.Euler(0,yaw,0);
            root.localScale=Vector3.one*size;
            body.localRotation=Quaternion.Euler(3*pulse-5*charge+8*snap-10*pain+19*f,4*Sin(t*1.81f),4*pain+21*f);
            head.localRotation=Quaternion.Euler(5-8*charge+13*snap+3*pulse,9*Sin(t*1.38f),-5*Cos(t*2.27f));
            if(drake)
            {
                neck.localRotation=Quaternion.Euler(7*pulse-16*charge+17*snap+28*f,6*Sin(t*1.28f),0);
                jaw.localRotation=Quaternion.Euler(9+7*pulse+37*charge+29*snap+11*pain,0,0);
                for(int i=0;i<2;i++)
                {
                    float sign=i==0?-1:1;
                    wings[i].localRotation=Quaternion.Euler(6*Cos(t*3.7f),sign*(12+5*pulse+26*f),
                          sign*(15*Sin(t*3.78f)+8*charge-23*snap-42*f));
                }
                for(int i=0;i<4;i++) legs[i].localRotation=Quaternion.Euler(-3*pulse+2*Sin(t*3+i)-13*snap,0,0);
                for(int i=0;i<7;i++) tail[i].localRotation=Quaternion.Euler(4*Sin(2*t-i*.4f),9*Sin(2.51f*t-i*.56f),0);
            }
            else
            {
                for(int i=0;i<24;i++)
                {
                    float a=2.98f*t+1.411f*(i/3)-.74f*(i%3), reach=i%3==0?1:1.41f;
                    tendrils[i].localRotation=Quaternion.Euler((11*Sin(a)-10*snap+5*charge)*reach,8*Cos(a),
                        (13*Cos(a*.81f)+7*pain)*reach);
                }
            }
        }
    }
}
