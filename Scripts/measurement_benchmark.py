"""Local measurement benchmark. Statistics are not instrument certification.

Input contract: docs/MEASUREMENT_ACCURACY_AND_WALL_THICKNESS.md.
No network, inference, geometry edits or automatic algorithm adoption.
"""
import argparse
import hashlib
import json
import math
import os
import tempfile
from pathlib import Path
import statistics


class InvalidBenchmark(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise InvalidBenchmark(message)


def label(value):
    return isinstance(value, str) and 0 < len(value.strip()) <= 200


def finite(value):
    return type(value) in (int, float) and math.isfinite(value)


def metrics(rows, expected):
    measured = [row for row in rows if row['status'] == 'measured']
    errors = [row['value'] - row['reference'] for row in measured]
    absolute = sorted(abs(value) for value in errors)
    # Linear interpolation of sorted absolute errors, p*(n-1).
    rank = 0.95 * (len(absolute) - 1) if absolute else 0
    low, high = math.floor(rank), math.ceil(rank)
    by_case = {}
    for row in measured:
        by_case.setdefault(row['caseID'], []).append(row['value'])
    repeat_groups = [values for values in by_case.values() if len(values) >= 2]
    dof = sum(len(values) - 1 for values in repeat_groups)
    variance_sum = 0.0
    for values in repeat_groups:
        mean = statistics.mean(values)
        variance_sum += sum((v-mean)**2 for v in values)
    rejected = sum(row['status'] == 'rejected' for row in rows)
    unresolved = expected - len(measured) - rejected
    return {
        'expected': expected, 'successful': len(measured), 'rejected': rejected, 'unresolved': unresolved,
        'successRate': len(measured) / expected, 'rejectedRate': rejected / expected,
        'unresolvedRate': unresolved / expected,
        'meanAbsoluteError': statistics.mean(absolute) if errors else None,
        'medianAbsoluteError': statistics.median(absolute) if errors else None,
        'rootMeanSquareError': math.sqrt(statistics.mean(v*v for v in errors)) if errors else None,
        'percentile95AbsoluteError': absolute[low] + (absolute[high]-absolute[low])*(rank-low) if errors else None,
        'maximumAbsoluteError': max(absolute) if errors else None,
        'bias': statistics.mean(errors) if errors else None,
        'repeatabilityPooledSampleSD': math.sqrt(variance_sum/dof) if dof else None,
        'repeatabilityDegreesOfFreedom': dof,
    }


def evaluate(document):
    require(type(document) is dict and type(document.get('schemaVersion')) is int and document['schemaVersion'] == 1, 'Unsupported schema')
    require(label(document.get('datasetID')), 'Missing dataset identity')
    kind = document.get('referenceKind')
    require(kind in ('synthetic', 'physical'), 'Reference kind must be explicit')
    reference = document.get('reference', {})
    require(type(reference) is dict, 'Invalid reference metadata')
    if kind == 'physical':
        require(reference.get('independent') is True, 'Physical references must be independently measured')
        require(all(label(reference.get(key)) for key in ('source', 'instrument', 'measuredAt', 'calibrationRecord')), 'Missing physical reference provenance')
    algorithms = document.get('algorithms')
    require(type(algorithms) is list and 1 <= len(algorithms) <= 20 and all(label(a) for a in algorithms), 'Invalid algorithms')
    require(len(set(algorithms)) == len(algorithms), 'Duplicate algorithm identity')
    cases = document.get('cases')
    require(type(cases) is list and 1 <= len(cases) <= 10000, 'Invalid reference cases')
    case_map, expected, groups = {}, {}, {}
    for case in cases:
        require(type(case) is dict and label(case.get('id')) and label(case.get('quantity')), 'Invalid case identity')
        cid = case['id']
        require(cid not in case_map, 'Duplicate reference case')
        require(case.get('unit') in ('m', 'm2', 'rad'), 'Unsupported unit; normalize explicitly')
        require(finite(case.get('referenceValue')) and 0 <= case['referenceValue'] <= 1e9, 'Invalid reference value')
        attempts = case.get('attempts')
        require(type(attempts) is list and 1 <= len(attempts) <= 1000 and all(label(a) for a in attempts), 'Invalid expected attempts')
        require(len(set(attempts)) == len(attempts), 'Duplicate expected attempt')
        case_map[cid] = case
        group = (case['quantity'], case['unit'])
        slots = groups.setdefault(group, [])
        for attempt in attempts:
            expected[(cid, attempt)] = case
            slots.append((cid, attempt))
        require(len(expected)*len(algorithms) <= 100000, 'Benchmark observation budget exceeded')
    observations = document.get('observations')
    require(type(observations) is list and len(observations) <= 100000, 'Invalid observations')
    observed = {}
    for observation in observations:
        require(type(observation) is dict and label(observation.get('algorithm')) and label(observation.get('caseID')) and label(observation.get('attempt')), 'Invalid observation identity')
        algorithm, cid, attempt = observation['algorithm'], observation['caseID'], observation['attempt']
        require(algorithm in algorithms and (cid, attempt) in expected, 'Observation outside reference protocol')
        key = (algorithm, cid, attempt)
        require(key not in observed, 'Duplicate observation')
        status = observation.get('status')
        require(status in ('measured', 'rejected', 'unresolved'), 'Invalid status')
        value = observation.get('value')
        if status == 'measured':
            require(finite(value) and 0 <= value <= 1e9, 'Invalid measured value')
        else:
            require(value is None, 'Unresolved/rejected observation cannot have a measurement')
        observed[key] = dict(caseID=cid, status=status, value=value, reference=case_map[cid]['referenceValue'])
    reports = []
    for (quantity, unit), slots in sorted(groups.items()):
        results = {}
        for algorithm in algorithms:
            rows = [observed[(algorithm, cid, attempt)] for cid, attempt in slots if (algorithm, cid, attempt) in observed]
            results[algorithm] = metrics(rows, len(slots))
        paired = []
        for index, first in enumerate(algorithms):
            for second in algorithms[index+1:]:
                pairs = [(observed.get((first,cid,attempt)), observed.get((second,cid,attempt))) for cid,attempt in slots]
                pairs = [(a,b) for a,b in pairs if a and b and a['status'] == b['status'] == 'measured']
                deltas = [abs(b['value']-b['reference'])-abs(a['value']-a['reference']) for a,b in pairs]
                paired.append(dict(first=first, second=second, jointlyMeasured=len(pairs), expected=len(slots),
                    meanAbsoluteErrorChangeSecondMinusFirst=statistics.mean(deltas) if deltas else None,
                    successRateChangeSecondMinusFirst=results[second]['successRate']-results[first]['successRate']))
        reports.append(dict(quantity=quantity, unit=unit, algorithms=results, pairedComparisons=paired))
    return dict(schemaVersion=1, datasetID=document['datasetID'], referenceKind=kind, reference=reference,
        physicalAcceptanceEstablished=False, referenceAudit='user-supplied; not independently audited by this tool',
        percentileMethod='linear interpolation at p*(n-1)', reports=reports)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, 'Duplicate JSON key')
        result[key] = value
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    require(args.input.resolve() != args.output.resolve(), 'Report must not overwrite reference input')
    require(args.input.stat().st_size <= 32*1024*1024, 'Input exceeds 32 MiB budget')
    raw = args.input.read_bytes()
    require(len(raw) <= 32*1024*1024, 'Input exceeds budget')
    report = evaluate(json.loads(raw, object_pairs_hook=unique_object))
    report['inputSHA256'] = hashlib.sha256(raw).hexdigest()
    encoded = json.dumps(report, indent=2, sort_keys=True, allow_nan=False)+'\n'
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=args.output.parent, delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(encoded)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, args.output)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


if __name__ == '__main__':
    main()
