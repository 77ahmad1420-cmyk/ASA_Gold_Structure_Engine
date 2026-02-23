#ifndef __ASA_BREAK_ENGINE_MQH__
#define __ASA_BREAK_ENGINE_MQH__

enum ENUM_BREAK_TYPE
  {
   BREAK_NONE=0,
   BREAK_TRUE,
   BREAK_FALSE
  };

//+------------------------------------------------------------------+
//| BreakEngine V1 (Refined)                                         |
//| Validates true/false breaks with directional + wick rejection.   |
//+------------------------------------------------------------------+
class CBreakEngine
  {
private:
   double Clamp100(const double value) const
     {
      return MathMax(0.0,MathMin(100.0,value));
     }

public:
   ENUM_BREAK_TYPE   BreakType;
   double            BreakStrengthScore;

   CBreakEngine()
     {
      BreakType=BREAK_NONE;
      BreakStrengthScore=0.0;
     }

   bool Evaluate(const double levelPrice,
                 const bool isBullBreak,
                 const double candleOpen,
                 const double candleClose,
                 const double candleHigh,
                 const double candleLow)
     {
      const double range=MathMax(candleHigh-candleLow,_Point);
      const double body=MathAbs(candleClose-candleOpen);
      const double bodyRatio=body/range;

      const bool closeOutside=isBullBreak ? (candleClose>levelPrice) : (candleClose<levelPrice);
      const bool closeBackInside=isBullBreak ? (candleClose<=levelPrice) : (candleClose>=levelPrice);

      // Candle direction must align with intended break side for TRUE break.
      const bool directionMatch=isBullBreak ? (candleClose>candleOpen) : (candleClose<candleOpen);

      const double upperWick=candleHigh-MathMax(candleOpen,candleClose);
      const double lowerWick=MathMin(candleOpen,candleClose)-candleLow;

      // Opposite wick = rejection against breakout direction.
      const double oppositeWick=isBullBreak ? lowerWick : upperWick;
      const double oppositeWickRatio=oppositeWick/range;

      // Break-side wick can also indicate rejection/fakeout when too large.
      const double breakSideWick=isBullBreak ? upperWick : lowerWick;
      const double breakSideWickRatio=breakSideWick/range;

      const bool bodyStrong=(bodyRatio>0.60);
      const bool oppositeWickSmall=(oppositeWickRatio<=0.25);

      // FALSE break conditions:
      // 1) close back inside level, OR
      // 2) strong rejection wick against break direction.
      const bool strongRejectionAgainstBreak=(oppositeWickRatio>=0.40 || breakSideWickRatio>=0.45);
      const bool isFalseBreak=(closeBackInside || strongRejectionAgainstBreak);

      // TRUE break conditions.
      const bool isTrueBreak=(closeOutside && directionMatch && bodyStrong && oppositeWickSmall);

      if(isTrueBreak)
        {
         BreakType=BREAK_TRUE;

         // Balanced normalized scoring (0..100).
         // Body dominance (0..60), close conviction (0..25), rejection penalty effect via wick quality (0..15).
         const double bodyScore=MathMin(60.0,(bodyRatio/1.0)*60.0);
         const double closeScore=25.0;
         const double wickQuality=MathMax(0.0,1.0-(oppositeWickRatio/0.25));
         const double wickScore=15.0*wickQuality;

         BreakStrengthScore=Clamp100(bodyScore+closeScore+wickScore);
         return true;
        }

      if(isFalseBreak)
        {
         BreakType=BREAK_FALSE;

         // False-break strength: emphasize rejection and lack of close conviction.
         const double insidePenalty=closeBackInside ? 35.0 : 0.0;
         const double rejectionScore=MathMin(50.0,MathMax(oppositeWickRatio,breakSideWickRatio)*100.0*0.5);
         const double weakBodyScore=MathMin(15.0,(1.0-MathMin(1.0,bodyRatio))*15.0);

         BreakStrengthScore=Clamp100(insidePenalty+rejectionScore+weakBodyScore);
         return true;
        }

      BreakType=BREAK_NONE;
      BreakStrengthScore=0.0;
      return false;
     }
  };

#endif // __ASA_BREAK_ENGINE_MQH__
