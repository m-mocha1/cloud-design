LB=a3508a040e08e4bfc97ccea93fb9fbb5-1220483594.eu-west-1.elb.amazonaws.com

for p in \
  /api/billing /api/pay /api/payments /api/purchase /api/checkout \
  /billing /pay /payments /purchase /checkout \
  /api/orders /orders /api/order /order
do
  code=$(curl -s -o /dev/null -w "%{http_code}" "http://$LB:3000$p")
  echo "$code  $p"
done
