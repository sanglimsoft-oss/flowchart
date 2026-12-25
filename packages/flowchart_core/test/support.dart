import 'package:flowchart_core/flowchart_core.dart';

Node node(String id,
        [double x = 0,
        double y = 0,
        NodeShape shape = NodeShape.process,
        double width = 100,
        double height = 50]) =>
    Node(id: id, shape: shape, bounds: Box(x, y, width, height));

Edge edge(String id, String from, String to,
        [EdgeStyle style = EdgeStyle.orthogonal]) =>
    Edge(id: id, from: from, to: to, style: style);
