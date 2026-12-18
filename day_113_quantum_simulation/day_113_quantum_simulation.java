class Day113QuantumSimulation {
    record C(double r,double i) {
        C add(C b){return new C(r+b.r,i+b.i);}
        C mul(C b){return new C(r*b.r-i*b.i,r*b.i+i*b.r);}
        C scale(double x){return new C(r*x,i*x);}
        C conj(){return new C(r,-i);}
        static C expi(double x){return new C(Math.cos(x),Math.sin(x));}
    }
    static C[] rx(C[]v,double t){double c=Math.cos(t/2);C s=new C(0,-Math.sin(t/2));return new C[]{v[0].scale(c).add(s.mul(v[1])),s.mul(v[0]).add(v[1].scale(c))};}
    static C[] rz(C[]v,double t){return new C[]{C.expi(-t/2).mul(v[0]),C.expi(t/2).mul(v[1])};}
    static double fidelity(C[]a,C[]b){C z=a[0].conj().mul(b[0]).add(a[1].conj().mul(b[1]));return z.r*z.r+z.i*z.i;}
    public static void main(String[]args){
        double a=.7,b=1.2,time=1,w=Math.hypot(a,b);int steps=80;
        double c=Math.cos(w*time),s=Math.sin(w*time)/w;
        C[] exact={new C(c,-b*s),new C(0,-a*s)},state={new C(1,0),new C(0,0)};
        double dt=time/steps;for(int i=0;i<steps;i++){state=rz(state,2*b*dt);state=rx(state,2*a*dt);}
        System.out.println("Hamiltonian H=aX+bZ, Trotter steps="+steps);
        System.out.println("Exact state: "+exact[0]+", "+exact[1]);
        System.out.println("Trotter state: "+state[0]+", "+state[1]);
        System.out.printf("Fidelity: %.10f%n",fidelity(exact,state));
    }
}