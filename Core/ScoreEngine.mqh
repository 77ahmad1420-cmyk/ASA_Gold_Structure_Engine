#ifndef __ASA_SCORE_ENGINE_MQH__
#define __ASA_SCORE_ENGINE_MQH__

//+------------------------------------------------------------------+
//| ScoreEngine V1                                                    |
//| Aggregates modular quality signals into total score /100.        |
//+------------------------------------------------------------------+
class CScoreEngine
  {
private:
   double ClampToWeight(const double value,const double weight) const
     {
      return MathMax(0.0,MathMin(weight,value));
     }

public:
   double            TotalScore;
   string            ScoreClass;

   CScoreEngine()
     {
      TotalScore=0.0;
      ScoreClass="Weak";
     }

   double Calculate(const double htfAlignment,   // 0..25
                    const double structureClarity,// 0..25
                    const double breakStrength,   // 0..20
                    const double momentum,        // 0..20
                    const double swingQuality)    // 0..10
     {
      double wHTF=ClampToWeight(htfAlignment,25.0);
      double wStruct=ClampToWeight(structureClarity,25.0);
      double wBreak=ClampToWeight(breakStrength,20.0);
      double wMomentum=ClampToWeight(momentum,20.0);
      double wSwing=ClampToWeight(swingQuality,10.0);

      TotalScore=MathMin(100.0,wHTF+wStruct+wBreak+wMomentum+wSwing);

      if(TotalScore>=75.0)
         ScoreClass="Strong";
      else if(TotalScore>=50.0)
         ScoreClass="Medium";
      else
         ScoreClass="Weak";

      return TotalScore;
     }
  };

#endif // __ASA_SCORE_ENGINE_MQH__
