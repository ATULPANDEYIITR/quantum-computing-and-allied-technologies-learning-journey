class Day114QuantumChemistry {
    static double energy(double t,double a,double b,double d){double c=Math.cos(t/2),s=Math.sin(t/2);return a*c*c+d*s*s+2*b*c*s;}
    public static void main(String[]args){
        double a=-1.05,b=.35,d=.55,exact=(a+d-Math.sqrt((a-d)*(a-d)+4*b*b))/2;
        double min=Double.POSITIVE_INFINITY,theta=0;int n=20000;
        for(int i=0;i<=n;i++){double t=-Math.PI+2*Math.PI*i/n,e=energy(t,a,b,d);if(e<min){min=e;theta=t;}}
        System.out.println("Illustrative two-state molecular Hamiltonian; not an ab initio result.");
        System.out.printf("Exact ground energy: %.8f%nVariational minimum: %.8f%nTheta: %.5f rad%nEnergy error: %.3e%n",exact,min,theta,min-exact);
    }
}