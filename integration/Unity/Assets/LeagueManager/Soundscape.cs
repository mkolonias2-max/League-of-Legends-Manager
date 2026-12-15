using UnityEngine;
using static UnityEngine.Mathf;

namespace LeagueManager
{
    // Short, authored envelopes, precomputed once. Hit timing follows the ledger,
    // never an audio timer. Seeking across a fight cannot retrigger its whole mix.
    public sealed class Soundscape : MonoBehaviour
    {
        const int Hz=22050;
        readonly AudioClip[] clips=new AudioClip[10];
        AudioSource bed, events;
        public bool Muted { get; private set; }

        public void Prepare()
        {
            bed=gameObject.AddComponent<AudioSource>();events=gameObject.AddComponent<AudioSource>();
            bed.playOnAwake=events.playOnAwake=false;
            bed.loop=true;bed.spatialBlend=events.spatialBlend=0;
            for(int i=0;i<clips.Length;i++)
                clips[i]=Design(i,i==0?8:i==8?1.67f:i==9?3.2f:.89f);
            bed.clip=clips[0];
            bed.volume=.25f;
            Mute(PlayerPrefs.GetInt("lm.quiet",0)!=0);
            bed.Play();
        }
        AudioClip Design(int k,float duration)
        {
            int length=(int)(Hz*duration);
            var samples=new float[length];
            var rng=new System.Random(k*77+41);
            float low=0,air=0;
            const float Tau=2*PI;
            for(int i=0;i<length;i++)
            {
                float t=(float)i/Hz, u=t/duration;
                float noise=(float)rng.NextDouble()*2-1;
                low=Lerp(low,noise,.051f); air=Lerp(air,noise,.29f);
                float rise=Min(1,t*120), body=rise*Exp(-t*5.31f);
                float deep=Sin(Tau*(47*t+3.32f*(1-Exp(-33*t))));
                float note=0;
                switch(k)
                {
                    case 0:
                        note=(Sin(Tau*55*t)*.207f+Sin(Tau*82.5f*t)*.167f+Sin(Tau*110.125f*t)*.081f+
                            low*.46f+Sin(Tau*164.875f*t)*.068f) *(.62f+.29f*Sin(Tau*t*.25f));
                        note*=Min(1,Min(u,1-u)*26);
                        break;
                    case 1: note=(deep*.763f+air*1.04f)*body+low*Exp(-t*2.99f); break;
                    case 2: note=(.34f*Sin(Tau*1174.66f*t)+.18f*Sin(Tau*1760*t)+.21f*Sin(Tau*2489*t)+.34f*noise)*body;break;
                    case 3: note=(Sin(Tau*(180*t+10*(1-Exp(-63*t)))+.8f*Sin(3702*t))*.57f+noise*.17f)*body;break;
                    case 4: note=(noise*.57f+deep*.55f+air*Sin(181*t))*body;break;
                    case 5: note=(.6f*deep+.42f*Sin(Tau*(135*t-54*t*t)+.95f*Sin(243*t))+low)*body;break;
                    case 6: note=(Sin(Tau*523.25f*t)+.48f*Sin(Tau*783.99f*t)+Sin(Tau*659.25f*t))*.31f*rise*Exp(-t*4);break;
                    case 7: note=(air+deep*.59f+noise*.34f)*body;break;
                    case 8: note=(deep*.84f+low*.94f+air*.45f)*rise*Exp(-t*3)+.19f*Sin(Tau*220*t)*body;break;
                    case 9:
                        for(int j=0;j<4;j++)
                        {
                            float elapsed=t-j*.183f;
                            float hz=j==0?146.83f:j==1?220:j==2?293.66f:369.99f;
                            if(elapsed>0)note+=.228f*Sin(Tau*hz*elapsed)*Min(1,elapsed*11)*Exp(-elapsed*1.449f);
                        }
                        break;
                }
                samples[i]=Clamp(note*Min(1,55*(1-u)),-1,1);
            }
            var clip=AudioClip.Create("Match " + k,length,1,Hz,false);
            clip.SetData(samples,0);return clip;
        }
        public void Mute(bool yes)
        {
            Muted=yes;bed.mute=events.mute=yes;PlayerPrefs.SetInt("lm.quiet",yes?1:0);
        }
        public void Silence() { events.Stop(); }
        public void Result(){ if(!Muted) events.PlayOneShot(clips[9],.64f); }
        public void Tick(Snapshot f,float last,float clock)
        {
            if(Muted)return;
            if(!f.IsFight)
            {
                if(f.kind=="tower" && last<3.19f && clock>=3.19f)events.PlayOneShot(clips[8],.49f);
                return;
            }
            foreach(var c in f.casts)
            {
                if(c.hit>clock || c.hit<=last)continue;
                int index=c.ko?8:c.fx=="fire"?1:c.fx=="ice"?2:c.fx=="beam"?3:c.fx=="storm"?4:
                    c.fx=="void"?5:c.fx=="heal" || c.fx=="bloom" || c.fx=="guard"?6:7;
                events.PlayOneShot(clips[index],c.ko ? .75f:.43f);
            }
        }
        void OnDestroy(){foreach(var clip in clips)if(clip)Destroy(clip);}
    }
}
