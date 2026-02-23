#ifndef __ASA_SWING_ENGINE_MQH__
#define __ASA_SWING_ENGINE_MQH__

//+------------------------------------------------------------------+
//| SwingEngine V1 (Refactored)                                      |
//| Strict no-repaint swing confirmation with single-shift evaluation|
//+------------------------------------------------------------------+
class CSwingEngine
  {
private:
   int               m_swingConfirmBars;
   double            m_atrMultiplier;
   int               m_minGoldPoints;
   int               m_lastEvaluatedShift;

   bool IsSwingHigh(const int shift,
                    const int rates_total,
                    const double &high[]) const
     {
      for(int i=1;i<=m_swingConfirmBars;i++)
        {
         if(shift-i<0 || shift+i>=rates_total)
            return false;

         // Confirmed pivot high: strictly above both left/right neighborhoods.
         if(high[shift]<=high[shift-i] || high[shift]<=high[shift+i])
            return false;
        }
      return true;
     }

   bool IsSwingLow(const int shift,
                   const int rates_total,
                   const double &low[]) const
     {
      for(int i=1;i<=m_swingConfirmBars;i++)
        {
         if(shift-i<0 || shift+i>=rates_total)
            return false;

         // Confirmed pivot low: strictly below both left/right neighborhoods.
         if(low[shift]>=low[shift-i] || low[shift]>=low[shift+i])
            return false;
        }
      return true;
     }

   double MinSwingDistance(const int shift,const double &atr[]) const
     {
      return MathMax(atr[shift]*m_atrMultiplier,m_minGoldPoints*_Point);
     }

   // Swing strength is based on the active leg only (latest high <-> latest low).
   void UpdateSwingStrength(const double &atr[])
     {
      if(lastSwingHighIndex<0 || lastSwingLowIndex<0)
        {
         swingStrengthScore=0.0;
         return;
        }

      int legIndex=MathMax(lastSwingHighIndex,lastSwingLowIndex);
      double legDistance=MathAbs(lastSwingHighPrice-lastSwingLowPrice);
      double baseline=MathMax(atr[legIndex],_Point);
      double normalized=legDistance/baseline;

      swingStrengthScore=MathMin(100.0,MathMax(0.0,normalized*20.0));
     }

public:
   double            lastSwingHighPrice;
   double            lastSwingLowPrice;
   int               lastSwingHighIndex;
   int               lastSwingLowIndex;
   double            swingStrengthScore;

   CSwingEngine()
     {
      m_swingConfirmBars=2;
      m_atrMultiplier=0.8;
      m_minGoldPoints=150;
      m_lastEvaluatedShift=-1;

      lastSwingHighPrice=0.0;
      lastSwingLowPrice=0.0;
      lastSwingHighIndex=-1;
      lastSwingLowIndex=-1;
      swingStrengthScore=0.0;
     }

   // Timeframe-aware confirmation bars (M1/M5=3, M15+=2)
   void ConfigureByTimeframe(const ENUM_TIMEFRAMES timeframe)
     {
      if(timeframe==PERIOD_M1 || timeframe==PERIOD_M5)
         m_swingConfirmBars=3;
      else
         m_swingConfirmBars=2;
     }

   // Evaluates only the newest fully confirmed candidate shift.
   bool Update(const int rates_total,
               const int prev_calculated,
               const double &high[],
               const double &low[],
               const double &atr[])
     {
      if(rates_total<((m_swingConfirmBars*2)+1))
         return false;

      int shift=rates_total-m_swingConfirmBars-1;
      if(shift<m_swingConfirmBars)
         return false;

      // Prevent historical re-evaluation and any backward modifications.
      if(shift<=m_lastEvaluatedShift && prev_calculated>0)
        {
         UpdateSwingStrength(atr);
         return false;
        }

      bool found=false;
      double minDistance=MinSwingDistance(shift,atr);

      if(IsSwingHigh(shift,rates_total,high))
        {
         bool canStore=(lastSwingHighIndex<0 || shift>lastSwingHighIndex);
         bool farEnough=(lastSwingHighIndex<0 || MathAbs(high[shift]-lastSwingHighPrice)>=minDistance);

         if(canStore && farEnough)
           {
            lastSwingHighPrice=high[shift];
            lastSwingHighIndex=shift;
            found=true;
           }
        }

      if(IsSwingLow(shift,rates_total,low))
        {
         bool canStore=(lastSwingLowIndex<0 || shift>lastSwingLowIndex);
         bool farEnough=(lastSwingLowIndex<0 || MathAbs(low[shift]-lastSwingLowPrice)>=minDistance);

         if(canStore && farEnough)
           {
            lastSwingLowPrice=low[shift];
            lastSwingLowIndex=shift;
            found=true;
           }
        }

      m_lastEvaluatedShift=shift;
      UpdateSwingStrength(atr);
      return found;
     }

   int ConfirmationBars() const { return m_swingConfirmBars; }
  };

#endif // __ASA_SWING_ENGINE_MQH__
