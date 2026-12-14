# What the router decides about a customer message, before the agent runs.
class Route < Schematist::Schema
  boolean :needs_order_data,
          description: "True when the message is about a specific order, shipment, delivery or customer account, so it needs a lookup."
  boolean :needs_policy,
          description: "True when the answer depends on store rules: returns, refunds, shipping, lost or late parcels, or membership."
  string :summary,
         description: "One short sentence saying what the customer wants."
end
