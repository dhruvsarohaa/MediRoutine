"""Extract literal S10 demo data from Swift; paths are explicit arguments."""
import json
import re
import sys
from pathlib import Path


def split_top(text, sep=','):
    out, start, depth, quoted, escape = [], 0, 0, False, False
    for i, c in enumerate(text):
        if quoted:
            if escape: escape = False
            elif c == '\\': escape = True
            elif c == '"': quoted = False
        elif c == '"': quoted = True
        elif c in '([': depth += 1
        elif c in ')]': depth -= 1
        elif c == sep and depth == 0:
            out.append(text[start:i].strip()); start = i + 1
    out.append(text[start:].strip())
    return [v for v in out if v]


def balanced(text, start):
    depth, quoted, escape = 0, False, False
    for i in range(start, len(text)):
        c = text[i]
        if quoted:
            if escape: escape = False
            elif c == '\\': escape = True
            elif c == '"': quoted = False
        elif c == '"': quoted = True
        elif c == '(': depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0: return text[start+1:i]
    raise ValueError('Unclosed constructor')


def value(text, variables):
    text = text.strip()
    if text.startswith('"'): return json.loads(text)
    if text.startswith('['): return [value(v, variables) for v in split_top(text[1:-1])]
    if '(' in text:
        return fields(balanced(text, text.index('(')), variables)
    if text in variables: return variables[text]
    if text == 'true': return True
    if text == 'false': return False
    if text == 'nil': return None
    return float(text) if '.' in text else int(text)


def fields(text, variables):
    return {v.split(':', 1)[0].strip(): value(v.split(':', 1)[1], variables) for v in split_top(text)}


def constructors(text, name, variables):
    return [fields(balanced(text, m.end()-1), variables) for m in re.finditer(r'\b'+name+r'\(', text)]


def main():
    source, schemes_view, savings_view, diet_view, output = map(Path, sys.argv[1:])
    source_text = source.read_text(encoding='utf-8')
    govt = source_text[source_text.index('func initializeGovtSchemes()'):source_text.index('// MARK: - Health Insurance &')]
    variables = {}
    for m in re.finditer(r'let (\w+) = SchemeStep\(', govt):
        variables[m.group(1)] = fields(balanced(govt, m.end()-1), variables)
    schemes = constructors(govt, 'GovtHealthScheme', variables)
    savings = constructors(source_text[source_text.index('// 2. Medicine Price'):source_text.index('// 3. Clinical Diet')], 'MedicinePriceComparison', {})
    meals = constructors(source_text[source_text.index('// 3. Clinical Diet'):source_text.index('// 4. Initial Voice')], 'DietMealPlan', {})
    diet = diet_view.read_text(encoding='utf-8')
    bullets = [json.loads(m.group(1)) for m in re.finditer(r'Text\(("(?:[^"\\]|\\.)*")\)', diet) if m.group(1).startswith('"\u2022') and '\\(' not in m.group(1)]
    tips = constructors(savings_view.read_text(encoding='utf-8').split('// MARK: - Medicine Price Card')[0], 'SavingsTipRow', {})
    rights = [json.loads(m.group(1)) for m in re.finditer(r'Text\(("(?:[^"\\]|\\.)*")\)', schemes_view.read_text(encoding='utf-8')) if m.group(1).startswith('"\u2022')]
    rights = [text for text in rights if len(text) > 2]
    counts = (len(schemes), len(savings), len(meals), len(bullets), len(tips), len(rights))
    assert counts == (6, 8, 4, 13, 5, 4), counts
    collections = {'kSchemeSeed': schemes, 'kSavingsSeed': savings, 'kMealSeed': meals, 'kDietNotes': [bullets[:3], bullets[3:6], bullets[6:9]], 'kFoodNotes': bullets[9:], 'kSavingsTips': tips, 'kSchemeRightsNotes': rights}
    lines = ['// Generated from DataStore.swift and S10 views. Source examples, not verified advice.']
    for name, data in collections.items():
        lines.append(f'const {name} = '+json.dumps(data, ensure_ascii=False, indent=2).replace('$', '\\$')+';')
    output.write_text('\n\n'.join(lines)+'\n', encoding='utf-8')
    print('Generated 6 schemes, 8 price examples, 4 meals and source notes.')


if __name__ == '__main__': main()
