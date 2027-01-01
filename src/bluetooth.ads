with System.Storage_Elements; use System.Storage_Elements;
with Interfaces;              use Interfaces;
with System;
with HAL;                     use HAL;
package Bluetooth is
   pragma Elaborate_Body;

   Test_CPU2_Flag : Boolean := False;

   procedure Status;
   procedure USB_To_HCI;
   procedure USB_To_HCI_V2;
   procedure HCI_To_USB_V2;


   task HCI_To_USB
      with CPU => 2;
private

   --  7. USB Bulk Serialization mode
   type HCI_Packet_Type is (HCI_Command, HCI_ACL, HCI_SCO, HCI_EVT) with Size => 8;
   for HCI_Packet_Type use
     (HCI_Command => 16#1#, HCI_ACL => 16#2#, HCI_SCO => 16#3#, HCI_EVT => 16#4#);

   type HCI_Command_Preamble is record
      OP_Code : Unsigned_16;
      Length  : Unsigned_8;
   end record;
   for HCI_Command_Preamble use
     record
       OP_Code at 0 range 0 .. 15;
       Length at 0 range 16 .. 23;
     end record;

   type HCI_ACL_Preamble is record
      Handle : Unsigned_16;
      Length : Unsigned_16;
   end record;
   for HCI_ACL_Preamble use
     record
       Handle at 0 range 0 .. 15;
       Length at 0 range 16 .. 31;
     end record;

   type HCI_SCO_Preamble is record
      Handle : Unsigned_16;
      Length : Unsigned_8;
   end record;
   for HCI_SCO_Preamble use
     record
       Handle at 0 range 0 .. 15;
       Length at 0 range 16 .. 23;
     end record;


   type HCI_EVT_Preamble is record
      Event_Code : Unsigned_8;
      Length     : Unsigned_8;
   end record;
   for HCI_EVT_Preamble use record
      Event_Code at 0 range 0 .. 7;
      Length at 0 range 8 .. 15;
   end record;

   type HCI_Preamble (Packet_Type : HCI_Packet_Type) is record
      case Packet_Type is
         when HCI_Command =>
            Command_Preamble : HCI_Command_Preamble;
         when HCI_ACL =>
            ACL_Preamble : HCI_ACL_Preamble;
         when HCI_SCO =>
            SCO_Preamble : HCI_SCO_Preamble;
         when HCI_EVT =>
            EVT_Preamble : HCI_EVT_Preamble;
      end case;
   end record;
   for HCI_Preamble use record
      Packet_Type       at 0 range 0 .. 7;
      Command_Preamble  at 1 range 0 .. 31;
      ACL_Preamble      at 1 range 0 .. 31;
      SCO_Preamble      at 1 range 0 .. 23;
      EVT_Preamble      at 1 range 0 .. 15;
   end record;


   type USB_RX_State is record
      In_Progress  : Boolean := False;
      Expected_Len : Storage_Count := 0;
      Received_Len : Storage_Count := 0;
      Data         : aliased Storage_Array (1 .. 2048) := (others => 0);
   end record;

   type Transfer_State (Max_Buffer_Size : Natural) is record
      In_Progress    : Boolean := False;
      Transfer_Total : Natural := 0;
      Transfer_Done  : Natural := 0;
      Transfer_Kind  : HCI_Packet_Type := HCI_Command;
      Data         : aliased UInt8_Array (1 .. Max_Buffer_Size) := (others => 0);
   end record;


   type CPU2_Status is (Idle, Fetching_HCI_Dat, Writing_To_USB);
end Bluetooth;
