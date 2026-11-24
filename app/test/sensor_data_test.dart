import 'package:app/models/sensor_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'parses the firmware BLE payload without fabricating missing values',
    () {
      final data = SensorData.fromBlePayload(
        'BPM:72|ACC_X:0.2|ACC_Y:0.5|ACC_Z:9.8|AUDIO:1200|ESTADO:NORMAL',
      );

      expect(data.bpm, 72);
      expect(data.accX, 0.2);
      expect(data.accZ, 9.8);
      expect(data.estado, 'NORMAL');
      expect(data.esAlerta, isFalse);
    },
  );

  test('rejects missing, duplicate, malformed and out-of-range fields', () {
    expect(
      () => SensorData.fromBlePayload('BPM:72|ESTADO:NORMAL'),
      throwsFormatException,
    );
    expect(
      () => SensorData.fromBlePayload(
        'BPM:72|BPM:73|ACC_X:0|ACC_Y:0|ACC_Z:9.8|AUDIO:0|ESTADO:NORMAL',
      ),
      throwsFormatException,
    );
    expect(
      () => SensorData.fromBlePayload(
        'BPM:400|ACC_X:0|ACC_Y:0|ACC_Z:9.8|AUDIO:0|ESTADO:NORMAL',
      ),
      throwsFormatException,
    );
    expect(
      () => SensorData.fromBlePayload(
        'BPM:72|ACC_X:NaN|ACC_Y:0|ACC_Z:9.8|AUDIO:0|ESTADO:NORMAL',
      ),
      throwsFormatException,
    );
  });
}
