"""Play the Flipper's live TIM16 speaker tone through the host audio device."""
import array
import math
import threading

from PySide6 import QtCore, QtMultimedia


class _ToneStream(QtCore.QIODevice):
    RATE = 48000

    def __init__(self, parent=None):
        super().__init__(parent)
        self.frequency = 0.0
        self.duty = 0.0
        self.phase = 0.0
        self.lock = threading.Lock()
        self.open(QtCore.QIODevice.ReadOnly)

    def set_tone(self, frequency, duty):
        with self.lock:
            self.frequency = max(0.0, float(frequency))
            self.duty = min(1.0, max(0.0, float(duty)))

    def readData(self, max_size):
        count = max(0, max_size // 2)
        if not count:
            return b""
        with self.lock:
            frequency, duty, phase = self.frequency, self.duty, self.phase
            if frequency <= 0 or duty <= 0:
                return bytes(count * 2)
            step = frequency / self.RATE
            samples = array.array("h")
            append = samples.append
            for _ in range(count):
                append(5600 if phase < duty else -5600)
                phase += step
                phase -= math.floor(phase)
            self.phase = phase
            return samples.tobytes()

    def writeData(self, data):
        return 0

    def bytesAvailable(self):
        return super().bytesAvailable() + 8192


class SpeakerOutput(QtCore.QObject):
    """A low-volume square wave with the firmware's frequency and duty cycle."""

    def __init__(self, parent=None):
        super().__init__(parent)
        fmt = QtMultimedia.QAudioFormat()
        fmt.setSampleRate(_ToneStream.RATE)
        fmt.setChannelCount(1)
        fmt.setSampleFormat(QtMultimedia.QAudioFormat.SampleFormat.Int16)
        device = QtMultimedia.QMediaDevices.defaultAudioOutput()
        if device.isNull():
            raise RuntimeError("no host audio output device")
        self.stream = _ToneStream(self)
        self.sink = QtMultimedia.QAudioSink(device, fmt, self)
        self.sink.setVolume(0.18)
        self.sink.start(self.stream)

    def set_tone(self, frequency_millihz, duty_ppm, muted=False):
        if muted:
            self.stream.set_tone(0, 0)
        else:
            self.stream.set_tone(frequency_millihz / 1000,
                                 duty_ppm / 1_000_000)
