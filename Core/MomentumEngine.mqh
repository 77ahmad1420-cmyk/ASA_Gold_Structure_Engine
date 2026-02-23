#ifndef __ASA_MOMENTUM_ENGINE_MQH__
#define __ASA_MOMENTUM_ENGINE_MQH__

//+------------------------------------------------------------------+
//| MomentumEngine V1 (Refined)                                      |
//| Normalized momentum from body/range, ATR expansion, and context. |
//+------------------------------------------------------------------+
class CMomentumEngine
  {
private:
   double Clamp01(const double value) const
     {
      return MathMax(0.0,MathMin(1.0,value));
     }

   double Clamp100(const double value) const
     {
      return MathMax(0.0,MathMin(100.0,value));
     }

public:
   double            MomentumScore;
   bool              IsBullishMomentum;

   CMomentumEngine()
     {
      MomentumScore=0.0;
      IsBullishMomentum=false;
     }

   // Computes a 0..100 momentum score with directional flag.
   double Calculate(const double open0,
                    const double close0,
                    const double high0,
                    const double low0,
                    const double open1,
                    const double close1,
                    const double high1,
                    const double low1,
                    const double atr0,
                    const double atr1)
     {
      const double range0=MathMax(high0-low0,_Point);
      const double body0=MathAbs(close0-open0);
      const double bodyRatio=Clamp01(body0/range0);

      // ATR expansion normalization: (atr0 - atr1) / atr1, clamped to [0..1].
      double atrExpansionRaw=0.0;
      if(atr1>_Point)
         atrExpansionRaw=(atr0-atr1)/atr1;
      const double atrFactor=Clamp01(atrExpansionRaw);

      // Previous candle body comparison, capped at 2.0 then normalized to [0..1].
      const double prevBody=MathMax(MathAbs(close1-open1),_Point);
      const double prevComparisonRaw=body0/prevBody;
      const double prevComparisonCapped=MathMin(2.0,prevComparisonRaw);
      const double prevFactor=Clamp01(prevComparisonCapped/2.0);

      // Direction detection from current candle impulse.
      IsBullishMomentum=(close0>=open0);

      // Weighted normalized blend => final 0..100
      // body/range 40%, ATR expansion 30%, previous comparison 30%.
      const double normalizedScore=(bodyRatio*0.40)+(atrFactor*0.30)+(prevFactor*0.30);
      MomentumScore=Clamp100(normalizedScore*100.0);

      return MomentumScore;
     }
  };

#endif // __ASA_MOMENTUM_ENGINE_MQH__
