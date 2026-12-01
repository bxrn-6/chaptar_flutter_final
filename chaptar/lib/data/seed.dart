import '../models.dart';

const _p1 =
    'The lamps along the quay flickered one by one, and Mara counted the ships she would never sail on. She had kept the map folded in her coat for eleven days, and every night the creases grew softer, as if the paper itself wanted to be opened.\n\n'
    'In the morning the harbour smelled of salt and diesel. A boy sold her a cup of tea and asked where she was headed. "North," she said, and for the first time the word did not sound like a lie.\n\n'
    'The road out of town climbed through terraces of olive trees, and by noon she could see the whole bay behind her, small and bright as a coin. She stopped at a wall to rest. Someone had carved initials into the stone, years ago, and she traced them with her thumb.\n\n'
    'By dusk she reached the inn at the pass. The keeper looked at her boots, then at her face, and without a word set a second plate on the table.';

List<Book> seedBooks() => [
      Book(id: 'b1', title: 'The Salt Road', author: 'Lina Mercado', genre: 'Fiction', color: 0, published: true, chapters: [
        Chapter('Chapter 1: The Quay', _p1),
        Chapter('Chapter 2: The Pass', _p1),
      ]),
      Book(id: 'b2', title: 'Cell Biology Essentials', author: 'Dr. R. Santos', genre: 'Academic', color: 3, published: true, chapters: [
        Chapter('Chapter 1: The Cell',
            'The cell is the basic unit of life. All living organisms are made of one or more cells, and every cell arises from a pre-existing cell.\n\nProkaryotic cells lack a nucleus, while eukaryotic cells keep their DNA inside a membrane-bound nucleus. Organelles such as mitochondria, ribosomes and the Golgi apparatus divide the cell\'s work into specialised compartments.\n\nThe plasma membrane controls what enters and leaves, using channels, pumps and receptors embedded in a lipid bilayer.'),
      ]),
      Book(id: 'b3', title: 'Tower of Static', author: 'Kai Villanueva', genre: 'Web novel', color: 1, published: true, chapters: [
        Chapter('Chapter 1: Signal Lost', _p1),
        Chapter('Chapter 2: Static', _p1),
        Chapter('Chapter 3: Reply', _p1),
      ]),
      Book(id: 'b4', title: 'Rice, Rain and Remembering', author: 'Ana Dizon', genre: 'Fiction', color: 2, published: true, chapters: [
        Chapter('Chapter 1: Planting', _p1),
      ]),
    ];
