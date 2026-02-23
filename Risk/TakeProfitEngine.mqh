#ifndef __ASA_TAKEPROFIT_ENGINE_MQH__
#define __ASA_TAKEPROFIT_ENGINE_MQH__

enum ENUM_TP_MODE
  {
   TP_RR=0,
   TP_STRUCTURE,
   TP_NEAREST,
   TP_FARTHEST,
   TP_SMART
  };

class CTakeProfitEngine
  {
public:
   double Calculate(const ENUM_TP_MODE mode,const double rrTarget,const double structuralTarget)
     {
      if(mode==TP_RR)
         return rrTarget;
      if(mode==TP_STRUCTURE)
         return structuralTarget;
      if(mode==TP_NEAREST)
         return MathMin(rrTarget,structuralTarget);
      if(mode==TP_FARTHEST)
         return MathMax(rrTarget,structuralTarget);
      return (rrTarget+structuralTarget)*0.5;
     }
  };

#endif // __ASA_TAKEPROFIT_ENGINE_MQH__
