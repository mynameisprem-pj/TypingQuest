import 'dart:math';

/// Common English words for open-ended tests.
const List<String> commonWords = [
  'the', 'and', 'to', 'a', 'of', 'in', 'is', 'it', 'you', 'that',
  'he', 'was', 'for', 'on', 'are', 'with', 'as', 'his', 'they', 'at',
  'be', 'this', 'from', 'or', 'one', 'had', 'by', 'word', 'but', 'not',
  'what', 'all', 'were', 'we', 'when', 'your', 'can', 'said', 'there',
  'use', 'an', 'each', 'which', 'she', 'do', 'how', 'their', 'if',
  'will', 'up', 'other', 'about', 'out', 'many', 'then', 'them',
  'these', 'so', 'some', 'her', 'would', 'make', 'like', 'him', 'has',
  'look', 'two', 'more', 'write', 'go', 'see', 'number', 'no', 'way',
  'could', 'people', 'my', 'than', 'first', 'water', 'been', 'call',
  'who', 'oil', 'its', 'now', 'find', 'long', 'down', 'day', 'did',
  'get', 'come', 'made', 'may', 'part', 'over', 'new', 'sound', 'take',
  'only', 'little', 'work', 'know', 'place', 'year', 'live', 'give',
  'most', 'very', 'after', 'thing', 'our', 'just', 'name', 'good',
  'sentence', 'man', 'think', 'say', 'great', 'where', 'help',
  'through', 'much', 'before', 'line', 'right', 'too', 'mean', 'old',
  'any', 'same', 'tell', 'boy', 'following', 'came', 'want', 'show',
  'also', 'around', 'form', 'small', 'set', 'put', 'end', 'does',
  'another', 'well', 'large', 'need', 'big', 'high', 'such', 'turn',
  'here', 'why', 'went', 'men', 'read', 'land', 'different', 'home',
  'move', 'try', 'kind', 'hand', 'picture', 'again', 'change', 'off',
  'play', 'spell', 'air', 'away', 'animal', 'house', 'point', 'page',
  'letter', 'mother', 'answer', 'found', 'study', 'still', 'learn',
  'should', 'world', 'school', 'keep', 'plant', 'cover', 'food', 'sun',
  'computer', 'type', 'fast', 'practice', 'keyboard', 'finger', 'speed',
  'level', 'Nepal', 'mountain', 'student', 'teacher', 'class', 'book',
];

final _rng = Random();

/// Random words, never the same one twice in a row.
List<String> randomWords(int count) {
  final out = <String>[];
  while (out.length < count) {
    final w = commonWords[_rng.nextInt(commonWords.length)];
    if (out.isEmpty || out.last != w) out.add(w);
  }
  return out;
}
