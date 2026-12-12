import copy
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from measurement_benchmark import evaluate, InvalidBenchmark, unique_object


class MeasurementBenchmarkTests(unittest.TestCase):
    def fixture(self):
        return dict(schemaVersion=1,datasetID='synthetic-known-thickness',referenceKind='synthetic',
            algorithms=['baseline','candidate'],cases=[dict(id='wall',quantity='finishedThickness',unit='m',referenceValue=0.24,attempts=['a','b','c','d'])],
            observations=[dict(algorithm='baseline',caseID='wall',attempt=a,status='measured',value=v)
                for a,v in zip('abcd',[0.23,0.24,0.26,0.27])])

    def test_known_statistics_and_missing_attempts_stay_in_denominator(self):
        report = evaluate(self.fixture())
        stats = report['reports'][0]['algorithms']['baseline']
        self.assertAlmostEqual(stats['meanAbsoluteError'],0.015)
        self.assertAlmostEqual(stats['medianAbsoluteError'],0.015)
        self.assertAlmostEqual(stats['rootMeanSquareError'],math.sqrt(0.0014/4))
        self.assertAlmostEqual(stats['percentile95AbsoluteError'],0.0285)
        self.assertAlmostEqual(stats['maximumAbsoluteError'],0.03)
        self.assertAlmostEqual(stats['bias'],0.01)
        self.assertAlmostEqual(stats['repeatabilityPooledSampleSD'],math.sqrt(0.001/3))
        missing = report['reports'][0]['algorithms']['candidate']
        self.assertEqual(missing['unresolved'],4)
        self.assertEqual(missing['unresolvedRate'],1)
        self.assertIsNone(missing['rootMeanSquareError'])
        self.assertIsNone(missing['repeatabilityPooledSampleSD'])
        self.assertFalse(report['physicalAcceptanceEstablished'])

    def test_improved_success_only_error_cannot_hide_missing_or_rejected_outputs(self):
        data = self.fixture()
        data['observations'] += [dict(algorithm='candidate',caseID='wall',attempt='a',status='measured',value=0.24),
            dict(algorithm='candidate',caseID='wall',attempt='b',status='rejected')]
        group = evaluate(data)['reports'][0]
        self.assertEqual(group['algorithms']['candidate']['successRate'],0.25)
        self.assertEqual(group['algorithms']['candidate']['rejectedRate'],0.25)
        self.assertEqual(group['algorithms']['candidate']['unresolvedRate'],0.5)
        pair = group['pairedComparisons'][0]
        self.assertEqual(pair['jointlyMeasured'],1)
        self.assertEqual(pair['successRateChangeSecondMinusFirst'],-0.75)
        self.assertAlmostEqual(pair['meanAbsoluteErrorChangeSecondMinusFirst'],-0.01)

    def test_units_and_registration_are_reported_separately(self):
        data = self.fixture()
        data['cases'] += [dict(id='area',quantity='floorArea',unit='m2',referenceValue=20,attempts=['a']),
            dict(id='registration',quantity='registration',unit='m',referenceValue=0,attempts=['a'])]
        data['observations'] += [dict(algorithm='baseline',caseID='area',attempt='a',status='measured',value=21),
            dict(algorithm='baseline',caseID='registration',attempt='a',status='measured',value=0.02)]
        groups = {r['quantity']:r for r in evaluate(data)['reports']}
        self.assertEqual(groups['floorArea']['unit'],'m2')
        self.assertEqual(groups['registration']['algorithms']['baseline']['meanAbsoluteError'],0.02)
        self.assertIsNone(groups['registration']['algorithms']['baseline']['repeatabilityPooledSampleSD'])

    def test_invalid_or_duplicate_observations_reject(self):
        for value in [float('nan'),float('inf'),True,-1]:
            data = self.fixture(); data['observations'][0]['value'] = value
            with self.assertRaises(InvalidBenchmark): evaluate(data)
        data = self.fixture();data['observations'].append(copy.deepcopy(data['observations'][0]))
        with self.assertRaises(InvalidBenchmark): evaluate(data)
        data = self.fixture();data['observations'][0]['caseID'] = 'unknown'
        with self.assertRaises(InvalidBenchmark): evaluate(data)
        data = self.fixture();data['cases'][0]['attempts'].append('a')
        with self.assertRaises(InvalidBenchmark): evaluate(data)
        with self.assertRaises(InvalidBenchmark): json.loads('{"schemaVersion":1,"schemaVersion":2}',object_pairs_hook=unique_object)

    def test_physical_label_requires_reference_provenance_and_is_not_certification(self):
        data = self.fixture();data['referenceKind'] = 'physical'
        with self.assertRaises(InvalidBenchmark): evaluate(data)
        data['reference'] = dict(independent=True,source='independent field record',instrument='reference instrument ID',
            measuredAt='2026-12-12T10:00:00Z',calibrationRecord='reference calibration record ID')
        report = evaluate(data)
        self.assertFalse(report['physicalAcceptanceEstablished'])
        self.assertEqual(report['reference'],data['reference'])

    def test_cli_retains_input_bytes_and_hashes_report(self):
        import hashlib
        with tempfile.TemporaryDirectory() as root:
            source = Path(root)/'reference.json';target = Path(root)/'report.json'
            raw = json.dumps(self.fixture()).encode();source.write_bytes(raw)
            result = subprocess.run([sys.executable,str(Path(__file__).with_name('measurement_benchmark.py')),str(source),'--output',str(target)],capture_output=True)
            self.assertEqual(result.returncode,0,result.stderr.decode())
            self.assertEqual(source.read_bytes(),raw)
            self.assertEqual(json.loads(target.read_text())['inputSHA256'],hashlib.sha256(raw).hexdigest())


if __name__ == '__main__':
    unittest.main()
