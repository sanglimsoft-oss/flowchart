import 'package:flowchart_core/flowchart_core.dart';

const _korean = {
  'Open app': '앱 열기',
  'Enter email\nand password': '이메일과\n비밀번호 입력',
  'Match?': '일치?',
  'Show error': '오류 표시',
  'Signed in': '로그인 완료',
  'Return requested': '반품 요청',
  'Inspect item': '상품 확인',
  'Unused?': '미사용?',
  'Refund payment': '환불 처리',
  'Send item back': '상품 반송',
  'Close case': '처리 종료',
  'Keep a photo\nof the item': '상품 사진을\n남겨 둘 것',
  'Alarm rings': '알람 울림',
  'Wash up': '씻기',
  'Time to cook?': '요리할 시간?',
  'Make breakfast': '아침 만들기',
  'Grab a banana': '바나나 챙기기',
  'Head out': '외출',
  'Yes': '예',
  'No': '아니오',
};

const exampleNames = {
  'login': ('Sign-in flow', '로그인 흐름'),
  'return': ('Return handling', '반품 처리'),
  'morning': ('Morning routine', '아침 준비'),
};

/// The built-in example [key], with its text in the requested language.
Diagram exampleDiagram(String key, {required bool korean}) {
  final diagram = exampleDiagrams()[key]!;
  if (!korean) return diagram;
  return Diagram(
    nodes: [
      for (final n in diagram.nodes)
        n.copyWith(text: _korean[n.text] ?? n.text),
    ],
    edges: [
      for (final e in diagram.edges)
        e.copyWith(label: _korean[e.label] ?? e.label),
    ],
  );
}
