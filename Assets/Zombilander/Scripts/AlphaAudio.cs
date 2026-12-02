using UnityEngine;

namespace Zombilander
{
    public sealed class AlphaAudio:MonoBehaviour
    {
        public enum Cue { Swing, Hit, Pickup, Upgrade, Horde, Defeat }
        private AudioSource source;
        private AudioClip[] clips;
        private float lastHit=-10;
        private void Awake()
        {
            source=gameObject.AddComponent<AudioSource>();
            source.playOnAwake=false; source.spatialBlend=0; source.volume=.22f;
            clips=new AudioClip[6];
            for(int i=0;i<clips.Length;i++) clips[i]=Build((Cue)i);
        }
        public void Play(Cue cue)
        {
            if(cue==Cue.Hit && Time.unscaledTime-lastHit<.075f) return;
            if(cue==Cue.Hit) lastHit=Time.unscaledTime;
            if(source!=null) source.PlayOneShot(clips[(int)cue]);
        }
        private static AudioClip Build(Cue cue)
        {
            const int rate=22050;
            float duration=cue==Cue.Horde||cue==Cue.Defeat?.6f:.18f;
            float start=cue switch {Cue.Swing=>150,Cue.Hit=>85,Cue.Pickup=>740,Cue.Upgrade=>440,Cue.Horde=>115,_=>190};
            float end=cue switch {Cue.Swing=>55,Cue.Hit=>45,Cue.Pickup=>1020,Cue.Upgrade=>880,Cue.Horde=>75,_=>70};
            var data=new float[Mathf.CeilToInt(duration*rate)];
            var noise=new System.Random(155+(int)cue);
            float phase=0;
            for(int i=0;i<data.Length;i++)
            {
                float t=i/(float)(data.Length-1);
                phase+=Mathf.PI*2*Mathf.Lerp(start,end,t)/rate;
                float envelope=Mathf.Min(1,t*30)*(1-t)*(1-t);
                float signal=Mathf.Sin(phase)*.55f;
                if(cue==Cue.Swing||cue==Cue.Hit) signal+=(float)(noise.NextDouble()*2-1)*.25f;
                data[i]=signal*envelope;
            }
            var clip=AudioClip.Create(cue.ToString(),data.Length,1,rate,false);
            clip.SetData(data,0);
            return clip;
        }
        private void OnDestroy()
        {
            if(clips!=null) foreach(var clip in clips) if(clip!=null) Destroy(clip);
        }
    }
}
