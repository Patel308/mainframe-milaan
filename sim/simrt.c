/* C helpers behind the CICS simulation. PC only. */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <time.h>
static void put(const char*f,const void*d,size_t n){FILE*h=fopen(f,"wb");fwrite(d,1,n,h);fclose(h);}
static size_t get(const char*f,void*d,size_t n){FILE*h=fopen(f,"rb");if(!h)return 0;size_t r=fread(d,1,n,h);fclose(h);return r;}
int SIMSEND(char*m,char*a,int n){put("run/map.name",m,strlen(m));put("run/map.out",a,n);return 0;}
int SIMTEXT(char*a,int n){put("run/map.name","TEXT",4);put("run/map.out",a,n);return 0;}
/* 36 is MAPFAIL: the user pressed a key without typing anything */
int SIMRECV(char*a,int n){memset(a,0,n);get("run/map.in",a,n);for(int i=12;i<n;i++)if(a[i])return 0;return 36;}
/* SIM_DATE lets a demo use a fixed date. Otherwise it is today. */
int SIMDATE(char*d){const char*e=getenv("SIM_DATE");char b[11];if(e&&strlen(e)==10)memcpy(d,e,10);
  else{time_t t=time(NULL);strftime(b,sizeof b,"%Y-%m-%d",localtime(&t));memcpy(d,b,10);}return 0;}
int SIMXCTL(char*p){put("run/next.pgm",p,strlen(p));return 0;}
int SIMRETN(char*t,char*c,int n){put("run/next.trn",t,4);put("run/comm",c,n);return 0;}
int SIMLOAD(char*c,int n){return (int)get("run/comm",c,n);}
