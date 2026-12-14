#import <Foundation/Foundation.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <unistd.h>
#import <string.h>
#import "RAOPReceiver.h"

@interface RAOPReceiver (SessionTestPrivate)
- (void)resetSessionAfterDisconnectKeepingLastSource:(BOOL)keepLastSource;
@end

@interface MemoryProbe : NSObject {
    NSConditionLock *signal;
}
- (id)initWithSignal:(NSConditionLock *)releaseSignal;
@end

@implementation MemoryProbe
- (id)initWithSignal:(NSConditionLock *)releaseSignal {
    self = [super init];
    if (self != nil) signal = [releaseSignal retain];
    return self;
}
- (void)dealloc {
    [signal lock];
    NSInteger count = [signal condition];
    [signal unlockWithCondition:count + 1];
    [signal release];
    [super dealloc];
}
@end

@interface MemoryTestReceiver : RAOPReceiver {
    NSConditionLock *released;
    NSConditionLock *finished;
    int testConnection;
    BOOL testSessionCleanup;
}
- (void)startAudioWithSocket:(int)socketHandle;
- (void)startRTSPWithSocket:(int)socketHandle;
- (void)startStreamingRTSPWithSocket:(int)socketHandle;
- (void)markAudioActiveForTimeoutTest;
- (void)markPausedForTimeoutTest;
- (void)enableSessionCleanup;
- (void)seedTestSession;
- (BOOL)waitForReleasedCount:(NSInteger)count;
- (BOOL)waitUntilFinished;
- (BOOL)stopAndWait;
- (BOOL)hasFinished;
@end

@implementation MemoryTestReceiver
- (id)init {
    self = [super init];
    if (self != nil) {
        released = [[NSConditionLock alloc] initWithCondition:0];
        finished = [[NSConditionLock alloc] initWithCondition:0];
        testConnection = -1;
    }
    return self;
}
- (void)recordTemporaryObject {
    [[[MemoryProbe alloc] initWithSignal:released] autorelease];
}
- (BOOL)validateRTPPacket:(NSData *)packet {
    (void)packet;
    [self recordTemporaryObject];
    return NO;
}
- (void)updateDACPIdentityFromHeaders:(NSDictionary *)headers {
    (void)headers;
    [self recordTemporaryObject];
}
- (void)resetSessionAfterDisconnectKeepingLastSource:(BOOL)keepLastSource {
    if (testSessionCleanup) [super resetSessionAfterDisconnectKeepingLastSource:keepLastSource];
}
- (void)enableSessionCleanup { testSessionCleanup = YES; }
- (void)seedTestSession {
    @synchronized(self) {
        isSetupComplete = YES;
        isPlaying = NO;
        elapsedPlaybackTime = 42.0;
        trackDuration = 180.0;
        [currentTitle release];
        currentTitle = [@"Test track" copy];
        [trackName release];
        trackName = [@"Test track" copy];
        [connectedDeviceName release];
        connectedDeviceName = [@"Test sender" copy];
    }
}
- (void)startAudioWithSocket:(int)socketHandle {
    acceptingRTSP = YES;
    isSetupComplete = YES;
    audioSocket = socketHandle;
    [NSThread detachNewThreadSelector:@selector(runAudio) toTarget:self withObject:nil];
}
- (void)startRTSPWithSocket:(int)socketHandle {
    [finished lock];
    [finished unlockWithCondition:0];
    acceptingRTSP = YES;
    testConnection = socketHandle;
    [NSThread detachNewThreadSelector:@selector(runRTSP) toTarget:self withObject:nil];
}
- (void)startStreamingRTSPWithSocket:(int)socketHandle {
    acceptingRTSP = YES;
    testConnection = socketHandle;
    [NSThread detachNewThreadSelector:@selector(runRTSP) toTarget:self withObject:nil];
}
- (void)markAudioActiveForTimeoutTest {
    @synchronized(self) {
        incomingSessionActive = YES;
        isPlaying = YES;
        isSetupComplete = YES;
        lastAudioPacketTime = [[NSDate date] timeIntervalSince1970];
    }
}
- (void)markPausedForTimeoutTest {
    @synchronized(self) {
        isPlaying = NO;
        lastAudioPacketTime = 0.0;
    }
}
- (void)runAudio {
    [self receiveAudioPackets];
    [finished lock];
    [finished unlockWithCondition:1];
}
- (void)runRTSP {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    [self handleRTSPConnection:testConnection];
    close(testConnection);
    [pool drain];
    [finished lock];
    [finished unlockWithCondition:1];
}
- (BOOL)waitForReleasedCount:(NSInteger)count {
    BOOL acquired = [released lockWhenCondition:count beforeDate:[NSDate dateWithTimeIntervalSinceNow:3.0]];
    if (acquired) [released unlock];
    return acquired;
}
- (BOOL)waitUntilFinished {
    BOOL acquired = [finished lockWhenCondition:1 beforeDate:[NSDate dateWithTimeIntervalSinceNow:3.0]];
    if (acquired) [finished unlock];
    return acquired;
}
- (BOOL)stopAndWait {
    acceptingRTSP = NO;
    return [self waitUntilFinished];
}
- (BOOL)hasFinished {
    BOOL acquired = [finished lockWhenCondition:1 beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    if (acquired) [finished unlock];
    return acquired;
}
- (void)dealloc {
    [released release];
    [finished release];
    [super dealloc];
}
@end

static BOOL Check(BOOL condition, NSString *message) {
    if (!condition) NSLog(@"FAIL: %@", message);
    return condition;
}

static BOOL SendRTSPRequest(int socketHandle, NSString *request) {
    const char *bytes = [request UTF8String];
    if (send(socketHandle, bytes, strlen(bytes), 0) != (ssize_t)strlen(bytes)) return NO;
    char response[2048];
    size_t length = 0;
    response[0] = '\0';
    while (length < sizeof(response) - 1 && strstr(response, "\r\n\r\n") == NULL) {
        ssize_t received = recv(socketHandle, response + length, sizeof(response) - 1 - length, 0);
        if (received <= 0) return NO;
        length += (size_t)received;
        response[length] = '\0';
    }
    return strstr(response, "RTSP/1.0 200 OK") != NULL;
}

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    BOOL passed = YES;
    int audioSocket = socket(AF_INET, SOCK_DGRAM, 0);
    int senderSocket = socket(AF_INET, SOCK_DGRAM, 0);
    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_len = sizeof(address);
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    BOOL audioReady = audioSocket >= 0 && senderSocket >= 0 &&
        bind(audioSocket, (struct sockaddr *)&address, sizeof(address)) == 0;
    passed &= Check(audioReady, @"audio test sockets must open");
    if (audioReady) {
        socklen_t addressLength = sizeof(address);
        getsockname(audioSocket, (struct sockaddr *)&address, &addressLength);
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver startAudioWithSocket:audioSocket];
        unsigned char packet[12] = { 0x80, 0x60 };
        NSInteger packetIndex;
        for (packetIndex = 1; packetIndex <= 3; packetIndex++) {
            passed &= Check(sendto(senderSocket, packet, sizeof(packet), 0,
                                   (struct sockaddr *)&address, addressLength) == sizeof(packet),
                            @"audio test packet must be sent");
            passed &= Check([receiver waitForReleasedCount:packetIndex],
                            @"audio packet temporaries must be released while the thread is running");
        }
        passed &= Check([receiver stopAndWait], @"audio receiver thread must stop");
        [receiver release];
    } else if (audioSocket >= 0) {
        close(audioSocket);
    }
    if (senderSocket >= 0) close(senderSocket);

    int sockets[2];
    BOOL rtspReady = socketpair(AF_UNIX, SOCK_STREAM, 0, sockets) == 0;
    passed &= Check(rtspReady, @"RTSP test sockets must open");
    if (rtspReady) {
        struct timeval timeout;
        timeout.tv_sec = 3;
        timeout.tv_usec = 0;
        setsockopt(sockets[0], SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver startRTSPWithSocket:sockets[1]];
        NSInteger requestIndex;
        for (requestIndex = 1; requestIndex <= 3; requestIndex++) {
            NSString *request = [NSString stringWithFormat:@"OPTIONS * RTSP/1.0\r\nCSeq: %ld\r\n\r\n", (long)requestIndex];
            passed &= Check(SendRTSPRequest(sockets[0], request), @"RTSP request must receive a response");
            passed &= Check([receiver waitForReleasedCount:requestIndex],
                            @"RTSP temporaries must be released before the connection closes");
        }
        NSString *artworkRequest = @"SET_PARAMETER * RTSP/1.0\r\nCSeq: 4\r\nContent-Type: image/jpeg\r\nContent-Length: 5\r\n\r\nABCDE";
        passed &= Check(SendRTSPRequest(sockets[0], artworkRequest), @"artwork request must receive a response");
        passed &= Check([receiver waitForReleasedCount:4], @"artwork request temporaries must be released");
        passed &= Check([[receiver coverArtData] isEqualToData:[@"ABCDE" dataUsingEncoding:NSASCIIStringEncoding]],
                        @"current artwork must remain available after the request pool drains");
        passed &= Check(SendRTSPRequest(sockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 5\r\n\r\n"),
                        @"RTSP connection must remain usable after artwork");
        passed &= Check([receiver waitForReleasedCount:5], @"subsequent request temporaries must be released");
        close(sockets[0]);
        passed &= Check([receiver stopAndWait], @"RTSP receiver thread must stop");
        [receiver release];
    }

    int streamingSockets[2];
    BOOL streamingReady = socketpair(AF_UNIX, SOCK_STREAM, 0, streamingSockets) == 0;
    passed &= Check(streamingReady, @"streaming RTSP test sockets must open");
    if (streamingReady) {
        struct timeval shortTimeout;
        shortTimeout.tv_sec = 0;
        shortTimeout.tv_usec = 100000;
        setsockopt(streamingSockets[1], SOL_SOCKET, SO_RCVTIMEO, &shortTimeout, sizeof(shortTimeout));
        struct timeval clientTimeout;
        clientTimeout.tv_sec = 2;
        clientTimeout.tv_usec = 0;
        setsockopt(streamingSockets[0], SOL_SOCKET, SO_RCVTIMEO, &clientTimeout, sizeof(clientTimeout));
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver startStreamingRTSPWithSocket:streamingSockets[1]];
        passed &= Check(SendRTSPRequest(streamingSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 1\r\n\r\n"),
                        @"active RTSP session should answer its first request");
        [receiver markAudioActiveForTimeoutTest];
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
        passed &= Check(![receiver hasFinished], @"active RTP should keep the RTSP session alive after a socket timeout");
        passed &= Check(SendRTSPRequest(streamingSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 2\r\n\r\n"),
                        @"active RTSP session should answer requests after a read timeout");
        [receiver markPausedForTimeoutTest];
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.35]];
        passed &= Check(![receiver hasFinished] && [receiver isConnected],
                        @"paused RTSP session should remain connected without audio across read timeouts");
        passed &= Check(SendRTSPRequest(streamingSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 3\r\n\r\n"),
                        @"paused RTSP session should still answer requests");
        close(streamingSockets[0]);
        passed &= Check([receiver waitUntilFinished], @"streaming RTSP receiver should stop after peer close");
        [receiver release];
    }

    int idleSockets[2];
    BOOL idleReady = socketpair(AF_UNIX, SOCK_STREAM, 0, idleSockets) == 0;
    passed &= Check(idleReady, @"idle RTSP test sockets must open");
    if (idleReady) {
        struct timeval shortTimeout;
        shortTimeout.tv_sec = 0;
        shortTimeout.tv_usec = 100000;
        setsockopt(idleSockets[1], SOL_SOCKET, SO_RCVTIMEO, &shortTimeout, sizeof(shortTimeout));
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver startRTSPWithSocket:idleSockets[1]];
        passed &= Check([receiver waitUntilFinished], @"idle connection without setup should still time out");
        close(idleSockets[0]);
        [receiver release];
    }

    int partialSockets[2];
    BOOL partialReady = socketpair(AF_UNIX, SOCK_STREAM, 0, partialSockets) == 0;
    passed &= Check(partialReady, @"partial-request test sockets must open");
    if (partialReady) {
        struct timeval shortTimeout;
        shortTimeout.tv_sec = 0;
        shortTimeout.tv_usec = 100000;
        setsockopt(partialSockets[1], SOL_SOCKET, SO_RCVTIMEO, &shortTimeout, sizeof(shortTimeout));
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver startRTSPWithSocket:partialSockets[1]];
        passed &= Check(SendRTSPRequest(partialSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 1\r\n\r\n"),
                        @"partial-request test session should respond");
        [receiver markPausedForTimeoutTest];
        [receiver seedTestSession];
        const char *partialRequest = "OPTIONS * RTSP/1.0\r\nCSeq:";
        passed &= Check(send(partialSockets[0], partialRequest, strlen(partialRequest), 0) == (ssize_t)strlen(partialRequest),
                        @"partial request should be sent");
        passed &= Check([receiver waitUntilFinished], @"a timed-out partial request must close rather than discard bytes");
        close(partialSockets[0]);
        passed &= Check([receiver stopAndWait], @"partial-request receiver should stop");
        [receiver release];
    }

    int teardownSockets[2];
    BOOL teardownReady = socketpair(AF_UNIX, SOCK_STREAM, 0, teardownSockets) == 0;
    passed &= Check(teardownReady, @"teardown RTSP test sockets must open");
    if (teardownReady) {
        MemoryTestReceiver *receiver = [[MemoryTestReceiver alloc] init];
        [receiver enableSessionCleanup];
        [receiver startRTSPWithSocket:teardownSockets[1]];
        passed &= Check(SendRTSPRequest(teardownSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 1\r\n\r\n"),
                        @"teardown test session should respond");
        [receiver seedTestSession];
        passed &= Check(SendRTSPRequest(teardownSockets[0], @"TEARDOWN * RTSP/1.0\r\nCSeq: 2\r\n\r\n"),
                        @"sender teardown should be acknowledged");
        passed &= Check([receiver waitUntilFinished], @"teardown session should end");
        passed &= Check(![receiver isConnected] && [receiver hasUncertainLastSource] &&
                        [[receiver trackName] isEqualToString:@"Test track"] &&
                        [[receiver connectedDeviceName] isEqualToString:@"Test sender"] &&
                        [receiver elapsedPlaybackTimeValue] == 42.0 &&
                        [receiver trackDurationValue] == 180.0 && ![receiver canControlSender],
                        @"teardown should retain the last track without claiming an active connection");
        close(teardownSockets[0]);

        int nextSockets[2];
        BOOL nextReady = socketpair(AF_UNIX, SOCK_STREAM, 0, nextSockets) == 0;
        passed &= Check(nextReady, @"next RTSP test sockets must open");
        if (nextReady) {
            [receiver startRTSPWithSocket:nextSockets[1]];
            passed &= Check(SendRTSPRequest(nextSockets[0], @"OPTIONS * RTSP/1.0\r\nCSeq: 1\r\n\r\n"),
                            @"new sender should be accepted after teardown");
            passed &= Check([receiver isConnected] && ![receiver hasUncertainLastSource] &&
                            [receiver trackName] == nil && [receiver trackDurationValue] == 0.0,
                            @"new session should clear the previous sender and track");
            [receiver seedTestSession];
            close(nextSockets[0]);
            passed &= Check([receiver waitUntilFinished], @"peer-close session should end");
            passed &= Check(![receiver isConnected] && ![receiver hasUncertainLastSource] &&
                            [receiver trackName] == nil,
                            @"an unexpected peer close should return to waiting");
        }
        [receiver release];
    }
    NSLog(@"Receiver memory tests %@", passed ? @"passed" : @"failed");
    [pool drain];
    return passed ? 0 : 1;
}