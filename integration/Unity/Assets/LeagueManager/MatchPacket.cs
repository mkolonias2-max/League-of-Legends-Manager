using System;
using System.IO;
using UnityEngine;

namespace LeagueManager
{
    // JsonUtility expects serializable fields with no nested arrays.
    // 0..4 and 5..9 correspond to TOP, JNG, MID, ADC and SUP on each side.
    // 10 is the neutral objective. Only the management app can settle a match.
    [Serializable] public sealed class Participant
    {
        public int id, role, kills, deaths, assists, gold, cs, damage, wards, laneDeaths, lanePositioning, laneCover, laneGank, laneDuel;
        public string name, champion;
    }

    [Serializable] public sealed class Spell
    {
        public int src, dst, amount, after;
        public bool ko;
        public float hit, duration;
        public string title, fx;
    }

    [Serializable] public sealed class Snapshot
    {
        public int time, side, lane, securedBy;
        public string kind, headline, encounter;
        public int[] kills, gold, towers, dragons, barons, laneTowers, hp;
        public float[] pressure;
        public float seconds;
        public bool objectiveStolen;
        public Participant[] players;
        public Spell[] casts;

        public Snapshot AsResult()
        {
            var result = (Snapshot)MemberwiseClone();
            result.encounter = "";
            return result;
        }

        public bool IsFight => !string.IsNullOrEmpty(encounter);
        public bool IsObjective => encounter == "dragon" || encounter == "baron";
    }

    [Serializable] public sealed class MatchPacket
    {
        public int format, winner, coachingVersion, coachFirst, coachSecond;
        public bool laneStats, objectiveSteals;
        public string[] teams;
        public Snapshot[] frames;

        static void Require(bool condition, string field)
        {
            if (!condition) throw new InvalidDataException("Invalid match field " + field);
        }

        public static MatchPacket Parse(string json)
        {
            Require(!string.IsNullOrEmpty(json) && json.Length < 1000000, "body");
            var p = JsonUtility.FromJson<MatchPacket>(json);
            Require(p != null && p.format == 1 && p.teams?.Length == 2, "format");
            Require(p.winner == 0 || p.winner == 1, "winner");
            Require(p.frames != null && p.frames.Length >= 2 && p.frames.Length <= 47, "frames");
            for (int i = 0; i < p.frames.Length; i++)
            {
                var f = p.frames[i];
                Require(f != null && f.time == i * 60, "clock");
                Require(f.players?.Length == 10 && f.kills?.Length == 2 && f.gold?.Length == 2 &&
                    f.dragons?.Length == 2 && f.barons?.Length == 2 && f.towers?.Length == 2 &&
                    f.laneTowers?.Length == 6 && f.pressure?.Length == 3, "scoreboard");
                for (int j = 0; j < 10; j++)
                {
                    var q = f.players[j];
                    Require(q != null && q.role == j % 5 && q.id == p.frames[0].players[j].id, "lineup");
                }
                if (!f.IsFight) continue;
                Require((f.IsObjective || f.encounter == "fight") && (f.securedBy == 0 || f.securedBy == 1), "encounter");
                Require(f.hp?.Length == 11 && f.casts != null && f.casts.Length > 0 && f.seconds > 0f, "health");
                var hp = (int[])f.hp.Clone();
                foreach (int value in hp) Require(value > 0, "starting hp");
                float last = 0;
                foreach (var c in f.casts)
                {
                    int limit = f.IsObjective ? 11 : 10;
                    Require(c != null && c.src >= 0 && c.src < limit && c.dst >= 0 && c.dst < limit, "target");
                    Require(c.hit >= last && c.hit < f.seconds && c.duration > 0, "cast timing");
                    Require(c.after == hp[c.dst] - c.amount && c.after >= 0 && c.after <= f.hp[c.dst], "impact");
                    last = c.hit;
                    hp[c.dst] = c.after;
                }
                if (f.IsObjective) Require(hp[10] == 0, "objective");
                if (f.objectiveStolen)
                {
                    var smite = f.casts[f.casts.Length-1];
                    Require(p.objectiveSteals && i>0 && f.IsObjective && smite.dst == 10 && smite.src == f.securedBy*5+1 && smite.ko && smite.title == "Smite steal", "steal attribution");
                    var before = p.frames[i-1];
                    var nowScore = f.encounter == "dragon" ? f.dragons : f.barons;
                    var oldScore = f.encounter == "dragon" ? before.dragons : before.barons;
                    Require(nowScore[f.securedBy] == oldScore[f.securedBy]+1 && nowScore[1-f.securedBy] == oldScore[1-f.securedBy], "steal ownership");
                }
            }
            var end = p.frames[p.frames.Length - 1];
            Require(end.kind == "nexus" && end.side == p.winner, "outcome");
            return p;
        }
    }
}
