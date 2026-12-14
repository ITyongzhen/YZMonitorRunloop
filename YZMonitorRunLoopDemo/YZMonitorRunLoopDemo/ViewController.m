#import "ViewController.h"
#import <YZMonitorRunloop/YZMonitorRunloop.h>

@interface ViewController ()
@property (nonatomic) UISwitch *monitorSwitch;
@property (nonatomic) UILabel *counter;
@property (nonatomic) UITextView *preview;
@property (nonatomic) NSUInteger stalls;
@property (nonatomic) BOOL scheduledLaunchStall;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    UILabel *title = [self label:@"YZMonitorRunloop" style:UIFontTextStyleTitle1];
    UILabel *status = [self label:@"主线程监控" style:UIFontTextStyleHeadline];
    self.monitorSwitch = [UISwitch new];
    self.monitorSwitch.on = YES;
    self.monitorSwitch.accessibilityLabel = status.text;
    [self.monitorSwitch addTarget:self action:@selector(updateMonitoring) forControlEvents:UIControlEventValueChanged];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[status, self.monitorSwitch]];
    row.alignment = UIStackViewAlignmentCenter;

    UILabel *hint = [self label:@"阈值 250 ms（50 ms × 5）。短任务应保持计数不变，连续阻塞一秒应新增一条。" style:UIFontTextStyleSubheadline];
    hint.textColor = UIColor.secondaryLabelColor;
    self.counter = [self label:@"已记录 0 次" style:UIFontTextStyleTitle2];
    self.preview = [UITextView new];
    self.preview.editable = NO;
    self.preview.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    self.preview.layer.cornerRadius = 12;
    self.preview.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.preview.textContainerInset = UIEdgeInsetsMake(14, 10, 14, 10);
    self.preview.text = @"还没有堆栈记录。点击上方按钮进行测试。";
    self.preview.accessibilityLabel = @"最近一次主线程堆栈";

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        title, row, hint,
        [self button:@"执行短任务 · 30 ms" action:@selector(shortTask) primary:NO],
        [self button:@"模拟卡顿 · 1 s" action:@selector(longTask) primary:YES],
        self.counter, self.preview
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-20],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40],
        [self.preview.heightAnchor constraintEqualToConstant:260]
    ]];

    YZMonitorRunloop *monitor = YZMonitorRunloop.sharedInstance;
    monitor.limitMillisecond = 50;
    monitor.standstillCount = 5;
    __weak typeof(self) weakSelf = self;
    monitor.callbackWhenStandStill = ^{
        NSString *sample = YZMonitorRunloop.sharedInstance.lastStack;
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) owner = weakSelf;
            owner.stalls += 1;
            owner.counter.text = [NSString stringWithFormat:@"已记录 %lu 次", (unsigned long)owner.stalls];
            owner.preview.text = sample;
            [owner.preview scrollRangeToVisible:NSMakeRange(0, 0)];
        });
    };
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    UIWindowScene *scene = self.view.window.windowScene;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(becameActive:) name:UISceneDidActivateNotification object:scene];
    [center addObserver:self selector:@selector(resignedActive:) name:UISceneWillDeactivateNotification object:scene];
    if (scene.activationState == UISceneActivationStateForegroundActive) [self updateMonitoring];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [YZMonitorRunloop.sharedInstance endMonitor];
}

- (UILabel *)label:(NSString *)text style:(UIFontTextStyle)style {
    UILabel *label = [UILabel new];
    label.numberOfLines = 0;
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.text = text;
    return label;
}

- (UIButton *)button:(NSString *)title action:(SEL)action primary:(BOOL)primary {
    UIButtonConfiguration *config = primary ? UIButtonConfiguration.filledButtonConfiguration : UIButtonConfiguration.tintedButtonConfiguration;
    config.title = title;
    config.buttonSize = UIButtonConfigurationSizeLarge;
    UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)updateMonitoring {
    if (!self.monitorSwitch.isOn) {
        [YZMonitorRunloop.sharedInstance endMonitor];
        return;
    }
    [YZMonitorRunloop.sharedInstance startMonitor];
    if (!self.scheduledLaunchStall && [NSProcessInfo.processInfo.arguments containsObject:@"--simulate-stall"]) {
        self.scheduledLaunchStall = YES;
        [self performSelector:@selector(longTask) withObject:nil afterDelay:1.0];
    }
}

- (void)becameActive:(NSNotification *)notification { [self updateMonitoring]; }
- (void)resignedActive:(NSNotification *)notification { [YZMonitorRunloop.sharedInstance endMonitor]; }
- (void)shortTask { [NSThread sleepForTimeInterval:0.03]; }
- (void)longTask { [NSThread sleepForTimeInterval:1.0]; }

@end
