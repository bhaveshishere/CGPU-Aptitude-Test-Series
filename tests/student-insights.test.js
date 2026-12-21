import test from 'node:test';
import assert from 'node:assert/strict';
import {topicForQuestion,topicMastery,confidenceCalibration,missedQuestionSet,weeklyStreak} from '../src/student-insights.js';
const sample=[['Number system','1+1',['1','2'],1],['Data Interpretation','Read the chart',['A','B'],0],['Verbal Ability','Choose synonym',['A','B'],1],['Logical Reasoning','Complete series',['A','B'],0]];
test('maps prompt taxonomy into the four stable mastery buckets',()=>{assert.deepEqual(sample.map(topicForQuestion),['Number System','DI','Verbal','Logical'])});
test('computes mastery rates while retaining empty categories',()=>{assert.deepEqual(topicMastery(sample,[1,1,0,0]),[{topic:'Number System',total:1,correct:1,percent:100},{topic:'DI',total:1,correct:0,percent:0},{topic:'Verbal',total:1,correct:0,percent:0},{topic:'Logical',total:1,correct:1,percent:100}]);assert.equal(topicMastery(sample.slice(0,1),[1])[1].total,0)});
test('confidence calibration ignores unanswered or untagged responses',()=>{assert.deepEqual(confidenceCalibration(sample,[1,1,0,-1],['sure','guessing','sure','sure']),{sure:{total:2,correct:1},guessing:{total:1,correct:0}})});
test('missed-only drill returns at most three original question snapshots',()=>{assert.deepEqual(missedQuestionSet(sample,[0,0,0,1]).map(item=>item.index),[0,2,3])});
test('weekly streak counts consecutive submissions and an explicitly used grace shield',()=>{assert.equal(weeklyStreak([{week:12},{week:11},{week:9}],[12,11,10,9]),2);assert.equal(weeklyStreak([{week:12},{week:11},{week:9}],[12,11,10,9],[{week:10}]),4)});
