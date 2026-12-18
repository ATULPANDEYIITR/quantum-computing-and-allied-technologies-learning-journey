// Day 112: Quantum Internet -- Java 17 teaching simulation.
import java.util.*;
class Day112QuantumInternet {
    record Edge(int to,double ms,double fidelity){}
    public static void main(String[] args) {
        List<List<Edge>> g=new ArrayList<>();for(int i=0;i<4;i++)g.add(new ArrayList<>());
        add(g,0,1,12,.98);add(g,0,2,20,.995);add(g,1,3,15,.97);add(g,2,3,9,.96);
        double[] d={0,Double.POSITIVE_INFINITY,Double.POSITIVE_INFINITY,Double.POSITIVE_INFINITY};
        double[] latency=new double[4], fidelity={1,0,0,0}; int[] prev={-1,-1,-1,-1}; boolean[] used=new boolean[4];
        for(int k=0;k<4;k++){int u=-1;for(int i=0;i<4;i++)if(!used[i]&&(u<0||d[i]<d[u]))u=i;
            if(u<0||!Double.isFinite(d[u]))break;used[u]=true;
            for(Edge e:g.get(u)){double c=d[u]+.03*e.ms()-Math.log(e.fidelity());
                if(c<d[e.to()]){d[e.to()]=c;latency[e.to()]=latency[u]+e.ms();fidelity[e.to()]=fidelity[u]*e.fidelity();prev[e.to()]=u;}}
        }
        List<Integer> path=new ArrayList<>();for(int v=3;v!=-1;v=prev[v])path.add(v);Collections.reverse(path);
        System.out.println("Route: "+path);System.out.printf("Latency %.1f ms; fidelity %.4f; cost %.4f%n",latency[3],fidelity[3],d[3]);
    }
    static void add(List<List<Edge>>g,int a,int b,double t,double f){g.get(a).add(new Edge(b,t,f));g.get(b).add(new Edge(a,t,f));}
}
