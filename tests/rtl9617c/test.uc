import { daily_rate, build_host_desired, diff_hostpol_commands } from 'qos_v2_hw';
let rows = ['08:00-18:00 100000 20000','18:00-00:00 30000 5000'];
for (let n=0; n<1440; n++) {
 let r = daily_rate(rows,n);
 if (n < 480 ? r != null : (r[0] != (n < 1080 ? 100000 : 30000) || r[1] != (n < 1080 ? 20000 : 5000))) die('minute '+n);
 let night = daily_rate('23:30-08:15 0 0',n);
 if ((night != null) != (n >= 1410 || n < 495)) die('night '+n);
}
if (daily_rate('08:00-08:00 1 2',480) || daily_rate('08:00-09:00 32768000 1',480)) die('validation');
let host = {mac:'02:11:22:33:44:55',ingress_kbps:'123',egress_kbps:'456'};
if (build_host_desired([host]).ordered[0].ingress_kbps != 123) die('default');
host.daily_rates = ['00:00-12:00 10 20','12:00-00:00 10 20'];
let plan = build_host_desired([host]);
if (plan.ordered[0].ingress_kbps != 20 || plan.ordered[0].egress_kbps != 10) die('direction');
if (length(diff_hostpol_commands(plan.ordered,plan.desired,plan.ordered))) die("unexpected rewrite");
let commands = diff_hostpol_commands([],plan.desired,plan.ordered);
if (commands[0] != "add 02:11:22:33:44:55 20 10") die("hardware command");
print("PASS\n");
